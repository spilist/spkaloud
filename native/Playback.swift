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
    let id:String
    let revision:String
    let duration:Int
    let cursor:Int
    let viewport:Range<Int>
    let selection:Range<Int>
    let kind:String
    let played:IndexSet

    func matches(_ summary:Response) -> Bool {
        summary.focusMs == nil && summary.id == id && summary.source?.revision == revision && summary.durationMs == duration
    }
}

struct SoundProgress {
    enum State { case unplayed, partial, played }
    let ranges:[Range<Int>]
    let gaps:[Range<Int>]
    let unknownGap:Bool
    private(set) var played = IndexSet()
    private var unplayed = IndexSet()

    init(_ summary:Response,_ duration:Int) {
        func intervals(_ values:[[Int]]?) -> [Range<Int>] {
            (values ?? []).compactMap { pair in
                guard pair.count == 2, 0 <= pair[0], pair[0] < pair[1], pair[1] <= duration else { return nil }
                return pair[0]..<pair[1]
            }
        }
        ranges = summary.microphone == true ? intervals(summary.soundMs) : []
        gaps = intervals(summary.gapsMs)
        unknownGap = gaps.isEmpty && summary.notes?.contains("micGap") == true
        for range in ranges { unplayed.insert(integersIn:range) }
    }

    mutating func restore(_ previous:IndexSet) {
        for range in previous.rangeView { record(range) }
    }

    func gap(at ms:Int) -> Range<Int>? {
        let index = gaps.lowerBound(ms+1) { $0.upperBound }
        return index < gaps.count && gaps[index].contains(ms) ? gaps[index] : nil
    }

    mutating func record(_ range:Range<Int>) {
        guard unplayed.intersects(integersIn:range) else { return }
        let first = ranges.lowerBound(range.lowerBound+1) { $0.upperBound }
        for sound in ranges[first...] {
            if sound.lowerBound >= range.upperBound { break }
            played.insert(integersIn:sound.clamped(to:range))
        }
        unplayed.remove(integersIn:range)
    }

    func remaining(in selection:Range<Int>) -> Int {
        unplayed.count(in:selection)
    }

    func state(in span:Range<Int>) -> State {
        guard played.intersects(integersIn:span) else { return .unplayed }
        return unplayed.intersects(integersIn:span) ? .partial : .played
    }

    func next(in selection:Range<Int>) -> Int? {
        guard let next = unplayed.integerGreaterThanOrEqualTo(selection.lowerBound), next < selection.upperBound else { return nil }
        return next
    }
}

@MainActor final class Playback {
    enum Issue { case movie, audio }
    let player:AVPlayer
    private let item:AVPlayerItem
    private let track:Track
    private let expectsAudio:Bool
    private var watches = [NSKeyValueObservation]()
    private var failure:NSObjectProtocol?
    private var observer:Any?
    private var seeking:Task<Void,Never>?
    private var previous:Int?
    private(set) var playing = false
    private(set) var issue:Issue?
    var updated:(()->Void)?

    init(_ path:String, _ track:Track, expectsAudio:Bool) {
        self.track = track
        self.expectsAudio = expectsAudio
        item = AVPlayerItem(asset:localMovie(path))
        player = AVPlayer(playerItem:item)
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
        failure = NotificationCenter.default.addObserver(forName:AVPlayerItem.failedToPlayToEndTimeNotification,object:item,queue:.main) { [weak self] _ in
            MainActor.assumeIsolated { self?.fail() }
        }
        observer = player.addPeriodicTimeObserver(forInterval:CMTime(value:60,timescale:1000),queue:.main) { [weak self] _ in
            MainActor.assumeIsolated { self?.advance() }
        }
    }

    private var hasAudio:Bool {
        item.tracks.contains { $0.isEnabled && $0.assetTrack?.mediaType == .audio }
    }

    private func checkTracks() {
        guard issue != .movie else { return }
        if item.status == .failed { fail(); return }
        guard item.status == .readyToPlay else { return }
        issue = expectsAudio && !hasAudio ? .audio : nil
        updated?()
    }

    private func fail() {
        issue = .movie
        stop()
        updated?()
    }

    private var time:Int? {
        let now = player.currentTime().convertScale(1000,method:.roundTowardZero)
        return now.isNumeric ? Int(now.value) : nil
    }

    private func sample() -> Int? {
        guard playing, seeking == nil, let now = time else { return nil }
        let moving = player.timeControlStatus == .playing
        let unmuted = issue == nil && !player.isMuted && player.volume > 0 && hasAudio
        if let previous, playbackStep(moving:moving,unmuted:unmuted,selection:track.selection,previous:previous,now:now) {
            track.sound.record(previous..<now)
        }
        previous = unmuted ? now : nil
        return now
    }

    func mute(_ muted:Bool) {
        guard player.isMuted != muted else { return }
        _ = sample()
        player.isMuted = muted
        previous = nil
    }

    private func seek() {
        guard issue != .movie else { updated?(); return }
        pause(updateCursor:false)
        seeking?.cancel()
        item.forwardPlaybackEndTime = .invalid
        let target = CMTime(value:Int64(track.cursor),timescale:1000)
        seeking = Task { [weak self,player] in
            guard !Task.isCancelled else { return }
            let finished = await player.seek(to:target,toleranceBefore:.zero,toleranceAfter:.zero)
            guard !Task.isCancelled, let self else { return }
            seeking = nil
            if !finished { playing = false }
            if playing { begin() }
            updated?()
        }
        updated?()
    }

    private func begin() {
        item.forwardPlaybackEndTime = CMTime(value:Int64(track.end),timescale:1000)
        previous = player.isMuted ? nil : time
        player.play()
    }

    func play(at ms:Int? = nil) {
        guard issue != .movie else { return }
        if let ms { track.select(ms) }
        else if !track.selection.contains(track.cursor) || track.cursor == track.end-1 { track.select(track.start) }
        playing = true
        if seeking == nil { begin() }
        updated?()
    }

    func pause(updateCursor:Bool = true) {
        if let now = sample(), updateCursor { track.cursor = min(track.duration-1,max(0,now)) }
        player.pause()
        previous = nil
        playing = false
    }

    private func advance() {
        guard let now = sample() else { return }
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
    }

    func close() {
        if let observer { player.removeTimeObserver(observer) }
        if let failure { NotificationCenter.default.removeObserver(failure) }
        watches.removeAll()
        observer = nil
        failure = nil
        stop()
    }
}
