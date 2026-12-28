import AVFoundation

extension Array {
    func lowerBound(_ ms:Int, _ time:(Element)->Int) -> Int {
        var lo = 0, hi = count
        while lo < hi {
            let mid = lo + (hi-lo)/2
            if time(self[mid]) < ms { lo = mid+1 } else { hi = mid }
        }
        return lo
    }
}

struct ReviewPosition {
    let input:ReviewInput
    let duration:Int
    let cursor:Int
    let viewport:Range<Int>
    let selection:Range<Int>
    let kind:String
    let played:IndexSet

    func matches(_ summary:Response) -> Bool {
        summary.focusMs == nil && summary.reviewInput == input && summary.durationMs == duration
    }
}

struct SoundProgress {
    enum TimelineState { case unplayed, partial, played }
    let ranges:[Range<Int>]
    let gaps:[Range<Int>]
    let unknownGap:Bool
    private(set) var played = IndexSet()
    private(set) var unavailable = IndexSet()
    private var unplayed = IndexSet()
    private var playable:[Range<Int>]

    init(_ summary:Response,_ duration:Int) {
        func intervals(_ values:[[Int]]?) -> [Range<Int>] {
            (values ?? []).compactMap { pair in
                guard pair.count == 2, 0 <= pair[0], pair[0] < pair[1], pair[1] <= duration else { return nil }
                return pair[0]..<pair[1]
            }
        }
        ranges = summary.microphone == true ? intervals(summary.soundMs) : []
        playable = ranges
        gaps = intervals(summary.gapsMs)
        unknownGap = gaps.isEmpty && summary.notes?.contains("micGap") == true
        for range in ranges { unplayed.insert(integersIn:range) }
    }

    mutating func restore(_ previous:IndexSet) {
        guard !previous.isEmpty else { return }
        played = previous.intersection(unplayed)
        unplayed.subtract(played)
    }

    mutating func limit(to media:IndexSet) {
        if !unavailable.isEmpty {
            unplayed.formUnion(unavailable)
            unavailable.removeAll()
            playable = ranges
        }
        guard let first = unplayed.first, let last = unplayed.last, !media.contains(integersIn:first...last) else { return }
        unavailable = unplayed.subtracting(media)
        guard !unavailable.isEmpty else { return }
        unplayed.subtract(unavailable)
        playable = Array(unplayed.rangeView)
    }

    func gap(at ms:Int) -> Range<Int>? {
        let index = gaps.lowerBound(ms+1) { $0.upperBound }
        return index < gaps.count && gaps[index].contains(ms) ? gaps[index] : nil
    }

    mutating func record(_ range:Range<Int>) {
        guard unplayed.intersects(integersIn:range) else { return }
        let first = playable.lowerBound(range.lowerBound+1) { $0.upperBound }
        for span in playable[first...] {
            if span.lowerBound >= range.upperBound { break }
            played.insert(integersIn:span.clamped(to:range))
        }
        unplayed.remove(integersIn:range)
    }

    func remaining(in selection:Range<Int>) -> Int {
        unplayed.count(in:selection)
    }

    func playableProgress(in span:Range<Int>) -> PlayableSound {
        playableSound(played:played.intersects(integersIn:span),pending:unplayed.intersects(integersIn:span))
    }

    func timelineState(in span:Range<Int>) -> TimelineState {
        guard played.intersects(integersIn:span) else { return .unplayed }
        return unplayed.intersects(integersIn:span) || unavailable.intersects(integersIn:span) ? .partial : .played
    }

    func next(in selection:Range<Int>) -> Int? {
        guard let next = unplayed.integerGreaterThanOrEqualTo(selection.lowerBound), next < selection.upperBound else { return nil }
        return next
    }
}

@MainActor final class Playback {
    enum Issue { case movie, audio, timing }
    enum Delay { case preparing, stalled, audioStalled }
    let layer:AVPlayerLayer
    private let original:AVPlayer
    private var player:AVPlayer
    private var isolateVideo = false
    private let item:AVPlayerItem
    private let track:Track
    private let expectsAudio:Bool
    private var watches = [NSKeyValueObservation]()
    private var failure:NSObjectProtocol?
    private var observer:Any?
    private var seeking:Task<Void,Never>?
    private var needsSeek = false
    private var loading:Task<Void,Never>?
    private var progress:Task<Void,Never>?
    private var audio:AVPlayerItemTrack?
    private var silenced = [AVPlayerItemTrack]()
    private var previous:Int?
    private(set) var playing = false
    private(set) var delay:Delay?
    private(set) var issue:Issue?
    var updated:(()->Void)?

    init(_ path:String, _ track:Track, expectsAudio:Bool) {
        self.track = track
        self.expectsAudio = expectsAudio
        item = AVPlayerItem(asset:localMovie(path))
        original = AVPlayer(playerItem:item)
        player = original
        layer = AVPlayerLayer(player:player)
        #if FIXTURE
        player.volume = 0.0001
        #endif
        track.changed = { [weak self] in self?.seek() }
        if track.cursor != 0 { seek() }
    }

    func observe() {
        watches = [
            item.observe(\.status,options:[.initial,.new]) { [weak self] _,_ in
                DispatchQueue.main.async { self?.checkTracks() }
            },
            item.observe(\.tracks,options:[.new]) { [weak self] _,_ in
                DispatchQueue.main.async { self?.checkTracks() }
            }
        ]
        attach()
    }

    private func attach() {
        failure = NotificationCenter.default.addObserver(forName:AVPlayerItem.failedToPlayToEndTimeNotification,object:player.currentItem,queue:.main) { [weak self, weak player] _ in
            MainActor.assumeIsolated {
                guard let self, player === self.player else { return }
                self.fail()
            }
        }
        observer = player.addPeriodicTimeObserver(forInterval:CMTime(value:60,timescale:1000),queue:.main) { [weak self, weak player] _ in
            MainActor.assumeIsolated {
                guard let self, player === self.player else { return }
                self.advance()
            }
        }
    }

    private func detach() {
        if let observer { player.removeTimeObserver(observer) }
        if let failure { NotificationCenter.default.removeObserver(failure) }
        observer = nil
        failure = nil
    }

    private func use(_ next:AVPlayer) {
        let live = observer != nil
        detach()
        player = next
        if live { attach() }
    }

    var canListen:Bool {
        issue == nil && loading == nil && audio?.isEnabled == true && !player.isMuted && player.volume > 0
    }

    private static func mediaTimes(_ segments:[AVAssetTrackSegment]) -> IndexSet {
        var result = IndexSet()
        for segment in segments where !segment.isEmpty {
            let span = segment.timeMapping.target
            let start = span.start.convertScale(1000,method:.roundTowardPositiveInfinity)
            let end = span.end.convertScale(1000,method:.roundTowardNegativeInfinity)
            guard start.isNumeric, end.isNumeric, end.value > max(0,start.value) else { continue }
            result.insert(integersIn:max(0,Int(start.value))..<Int(end.value))
        }
        return result
    }

    private func previewAudioTrack() -> AVPlayerItemTrack? {
        let tracks = item.tracks.filter { $0.assetTrack?.mediaType == .audio }
        silenced.removeAll { !tracks.contains($0) }
        if player.isMuted {
            for track in tracks where track.isEnabled {
                if !silenced.contains(track) { silenced.append(track) }
                track.isEnabled = false
            }
        } else {
            for track in silenced { track.isEnabled = true }
            silenced.removeAll()
        }
        return tracks.first { $0.isEnabled || silenced.contains($0) }
    }

    private func checkTracks() {
        guard observer != nil, issue != .movie else { return }
        if item.status == .failed { fail(); return }
        guard item.status == .readyToPlay else { return }
        let current = previewAudioTrack()
        guard expectsAudio else { return }
        if let current, current === audio { return }
        previous = nil
        loading?.cancel()
        loading = nil
        audio = current
        issue = current == nil ? .audio : nil
        if current == nil {
            track.sound.limit(to:IndexSet())
        } else if let asset = current?.assetTrack, !track.sound.ranges.isEmpty {
            loading = Task { [weak self] in
                let segments = try? await asset.load(.segments)
                guard !Task.isCancelled, let self else { return }
                loading = nil
                if let segments, !segments.isEmpty {
                    let media = Self.mediaTimes(segments)
                    if media.isEmpty { issue = .audio }
                    track.sound.limit(to:media)
                } else { issue = .timing }
                updated?()
            }
        }
        updated?()
    }

    private func fail() {
        issue = .movie
        stop()
        track.sound.limit(to:IndexSet())
        updated?()
    }

    private var time:Int? {
        let now = player.currentTime().convertScale(1000,method:.roundTowardZero)
        return now.isNumeric ? Int(now.value) : nil
    }

    private var clockStopped:Bool {
        player.timeControlStatus == .playing && player.currentItem?.timebase?.rate == 0
    }

    private func sample() -> Int? {
        guard playing, seeking == nil, let now = time else { return nil }
        let moving = player.timeControlStatus == .playing
        let unmuted = canListen
        if let previous, playbackStep(moving:moving,unmuted:unmuted,selection:track.selection,previous:previous,now:now) {
            track.sound.record(previous..<now)
        }
        previous = unmuted ? now : nil
        return now
    }

    func preview(silent:Bool) {
        let muted = !includeAudio(declared:expectsAudio,silent:silent)
        guard player.isMuted != muted else { return }
        if !muted || clockStopped { pause() }
        else { _ = sample() }
        if !muted && player !== original { use(original) }
        original.isMuted = muted
        delay = nil
        previous = nil
        checkTracks()
        if isolateVideo { seek() }
    }

    private func seek() {
        guard issue != .movie else { updated?(); return }
        pause(updateCursor:false)
        seeking?.cancel()
        needsSeek = false
        player.currentItem?.forwardPlaybackEndTime = .invalid
        let target = CMTime(value:Int64(track.cursor),timescale:1000)
        let video = isolateVideo && player === original && player.isMuted ? item.asset : nil
        seeking = Task { [weak self] in
            guard !Task.isCancelled else { return }
            if let video, let duration = try? await video.load(.duration),
               let tracks = try? await video.loadTracks(withMediaType:.video), tracks.count == 1,
               let composition = try? await videoComposition(tracks[0],CMTimeRange(start:.zero,duration:duration)),
               !Task.isCancelled {
                let silent = AVPlayer(playerItem:AVPlayerItem(asset:composition))
                silent.isMuted = true
                self?.use(silent)
            }
            guard !Task.isCancelled, let player = self?.player else { return }
            let finished = await player.seek(to:target,toleranceBefore:.zero,toleranceAfter:.zero)
            guard !Task.isCancelled, let self else { return }
            seeking = nil
            if finished && layer.player !== player { layer.player = player }
            needsSeek = !finished
            delay = finished ? nil : .stalled
            if !finished { playing = false }
            if playing { startWhenReady() }
            updated?()
        }
        updated?()
    }

    private func startWhenReady() {
        progress?.cancel()
        if seeking != nil {
            progress = Task { [weak self] in
                try? await Task.sleep(for:.seconds(3))
                guard !Task.isCancelled, let self, playing, seeking != nil else { return }
                delay = .preparing
                updated?()
            }
            return
        }
        player.currentItem?.forwardPlaybackEndTime = CMTime(value:Int64(track.end),timescale:1000)
        var position = time
        previous = canListen ? position : nil
        player.play()
        progress = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for:.seconds(3))
                guard !Task.isCancelled, let self, playing else { return }
                let status = player.timeControlStatus
                let current = status == .playing ? time : nil
                if retryPlayback(paused:status == .paused,running:status == .playing,previous:position,now:current) {
                    let checkAudio = current != nil && clockStopped && canListen
                    pause(updateCursor:false)
                    needsSeek = true
                    delay = checkAudio ? .audioStalled : .stalled
                    updated?()
                    return
                }
                if current == nil && delay == nil {
                    delay = .preparing
                    updated?()
                }
                position = current
            }
        }
    }

    func play(at ms:Int? = nil) {
        guard issue != .movie else { return }
        delay = nil
        if let ms { track.select(ms) }
        else if !track.selection.contains(track.cursor) || track.cursor == track.end-1 { track.select(track.start) }
        else if needsSeek { seek() }
        playing = true
        startWhenReady()
        updated?()
    }

    func pause(updateCursor:Bool = true) {
        progress?.cancel()
        progress = nil
        delay = nil
        if updateCursor, let now = sample() { track.cursor = min(track.duration-1,max(0,now)) }
        if playing {
            let stopped = clockStopped
            if stopped && canListen { isolateVideo = true }
            needsSeek = seeking != nil || stopped
        }
        player.pause()
        previous = nil
        playing = false
    }

    private func advance() {
        guard let now = sample() else { return }
        if delay == .preparing && player.timeControlStatus == .playing { delay = nil }
        if now >= track.end { play(at:track.start) }
        else {
            track.cursor = max(0,now)
            updated?()
        }
    }

    private func stop() {
        pause()
        seeking?.cancel()
        seeking = nil
        loading?.cancel()
        loading = nil
        audio = nil
        silenced.removeAll()
    }

    func close() {
        detach()
        watches.removeAll()
        stop()
    }
}
