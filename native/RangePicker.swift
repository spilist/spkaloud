import AppKit
import AVFoundation
import UniformTypeIdentifiers

@MainActor enum RecordingLabel {
    private static let session:DateFormatter = {
        let parser = DateFormatter()
        parser.locale = Locale(identifier:"en_US_POSIX")
        parser.dateFormat = "yyyy-MM-dd-HH-mm-ss-SSS"
        return parser
    }()

    private static let date:DateFormatter = {
        let formatter = DateFormatter()
        formatter.doesRelativeDateFormatting = true
        formatter.dateStyle = .short
        formatter.timeStyle = .medium
        return formatter
    }()

    static func title(_ id:String) -> String {
        let name = (id as NSString).lastPathComponent
        if let start = session.date(from:name) { return date.string(from:start) }
        return name
    }

    static func details(_ duration:Int,_ bytes:Int64?) -> String {
        let length = durationLabel(duration,exact:false)
        guard let bytes, bytes > 0 else { return length }
        return length+" · "+ByteCountFormatter.string(fromByteCount:bytes,countStyle:.file)
    }
}

struct Recent: Decodable {
    let id:String
    let inputRevision:String?
    var reviewInput:ReviewInput? { ReviewInput(id,inputRevision) }
    let durationMs:Int?
    let bytes:Int64?
    let scope:String?
    let previewMs:Int?
    let levels:[Int?]?

    @MainActor func thumbnail(in root:URL) async -> NSImage? {
        guard let previewMs else { return nil }
        let url = root.appendingPathComponent(id).appendingPathComponent("recording.mp4")
        let source = frameGenerator(localMovie(url.path),maximumSize:CGSize(width:144,height:80))
        guard let (frame,_) = try? await source.image(at:CMTime(value:CMTimeValue(previewMs),timescale:1000)), !Task.isCancelled else { return nil }
        let samples = levels ?? []
        return NSImage(size:NSSize(width:72,height:40),flipped:false) { rect in
            let scale = min(rect.width/CGFloat(frame.width),rect.height/CGFloat(frame.height))
            let w = CGFloat(frame.width)*scale, h = CGFloat(frame.height)*scale
            NSGraphicsContext.current?.cgContext.draw(frame,in:NSRect(x:(72-w)/2,y:(40-h)/2,width:w,height:h))
            if !samples.isEmpty {
                NSColor.black.withAlphaComponent(0.55).setFill()
                NSRect(x:0,y:0,width:72,height:10).fill()
                NSColor.white.setFill()
                let step = 72/CGFloat(samples.count)
                for (i,db) in samples.enumerated() {
                    guard let db else { continue }
                    NSRect(x:CGFloat(i)*step,y:1,width:max(1,step-1),height:max(1,8*pow(10,CGFloat(db)/40))).fill()
                }
            }
            return true
        }
    }
}

@MainActor private final class JumpMenu: NSMenu {
    enum Source { case notes, sound, gaps }
    let source:Source
    let indices:Range<Int>

    init(_ source:Source, _ indices:Range<Int>, _ receiver:NSMenuDelegate) {
        self.source = source
        self.indices = indices
        super.init(title:"")
        delegate = receiver
    }

    required init(coder:NSCoder) { fatalError() }
}

@MainActor final class RangePicker: NSObject, NSWindowDelegate, NSMenuDelegate {
    let track:Track
    let picture = NSView()
    let type = NSPopUpButton()
    let panel:NSPanel
    private var notes:[Tick.Note] { track.notes }
    private var sounds:[Range<Int>] { track.sound.ranges }
    private var chosenNote:Tick.Note?
    private var displayedNote:(note:Tick.Note, earlier:Bool, video:CGRect)?
    private let outline = NSView()
    private let caption = NSTextField(wrappingLabelWithString:"")
    private var ready:NSKeyValueObservation?
    private let playback:Playback
    private let preview = NSImageView()
    private let previewTime = NSTextField(labelWithString:"")
    private var previewAt:Int?
    private var pending:Task<Void,Never>?
    private let time = NSTextField(labelWithString:"")
    private let bounds = NSTextField(labelWithString:"")
    private let detail = NSTextField(labelWithString:"")
    private let warning = NSTextField(labelWithString:"")
    private let play = NSButton()
    private let back = NSButton()
    private let remaining = NSButton()
    private var displayedPosition:Int?
    private var displayedSelection:Range<Int>?
    private var displayedSeconds:Int?
    let input:ReviewInput
    var position:ReviewPosition {
        ReviewPosition(input:input,duration:track.duration,cursor:track.cursor,viewport:track.viewport,
                       selection:track.selection,kind:kind,played:track.sound.played)
    }

    init?(_ summary:Response,resume:ReviewPosition? = nil,
          screen:CGSize = NSScreen.main?.visibleFrame.size ?? CGSize(width:800,height:600)) {
        guard let duration = summary.durationMs, duration > 0, let path = summary.video, let input = summary.reviewInput else { return nil }
        self.input = input
        let sound = summary.microphone == true
        let previous = resume.flatMap { $0.matches(summary) ? $0 : nil }
        track = Track(summary,duration,previous)
        playback = Playback(path,track,expectsAudio:sound)
        let w = min(800,screen.width-48)
        panel = NSPanel(contentRect:.zero,styleMask:[.titled,.closable],backing:.buffered,defer:false)
        super.init()
        panel.title = RecordingLabel.title(input.id)
        panel.subtitle = RecordingLabel.details(duration,summary.bytes)
        panel.delegate = self
        panel.isReleasedWhenClosed = false
        panel.hidesOnDeactivate = false
        picture.wantsLayer = true
        picture.layer = playback.layer
        track.toolTip = label("두 손가락으로 확대 · 좌우 스크롤로 이동 · I와 O로 구간 설정","Pinch to zoom · Scroll sideways to pan · I and O set bounds")
        track.baseHint = track.toolTip
        func button(_ b:NSButton,_ title:String,_ action:Selector,_ key:String = "") -> NSButton {
            b.title = title
            b.bezelStyle = .rounded
            b.target = self
            b.action = action
            b.keyEquivalent = key
            return b
        }
        let reset = button(NSButton(),label("전체 선택","Select All"),#selector(all))
        let copy = button(NSButton(),label("저장 및 검토 요청 복사…","Save & Copy Request…"),#selector(copyOffer))
        let save = button(NSButton(),label("저장…","Save…"),#selector(saveOffer),"\r")
        _ = button(play,label("반복 재생","Loop"),#selector(toggle)," ")
        play.widthAnchor.constraint(equalToConstant:max(66,play.intrinsicContentSize.width)).isActive = true
        _ = button(back,"",#selector(replay))
        let earlier = label("5초 전부터 재생","Play from 5 seconds earlier")
        back.image = NSImage(systemSymbolName:"gobackward.5",accessibilityDescription:earlier)
        back.toolTip = earlier
        time.font = .monospacedDigitSystemFont(ofSize:12,weight:.regular)
        bounds.font = time.font
        detail.font = .systemFont(ofSize:12)
        detail.textColor = .secondaryLabelColor
        let movie = sound ? label("영상과 소리","Video + Sound") : label("영상","Video")
        let clip = sound ? label("영상·소리·이벤트","Video + Sound + Events") : label("영상과 이벤트","Video + Events")
        for (key,title) in [("video",movie),("silent",label("무음 영상","Silent Video")),("audio",label("소리만","Audio Only")),("clip",clip)] {
            if !sound && (key=="silent" || key=="audio") || key=="clip" && summary.eventLog == nil { continue }
            type.addItem(withTitle:title)
            type.lastItem?.representedObject = key
        }
        type.setAccessibilityLabel(label("저장 형식","Save as"))
        type.target = self
        type.action = #selector(changeType)
        var markers:[NSView] = []
        func jumps(_ source:JumpMenu.Source,_ title:String,_ count:Int) -> NSPopUpButton {
            let button = NSPopUpButton(frame:.zero,pullsDown:true)
            button.menu = JumpMenu(source,0..<count,self)
            let unit = source == .gaps ? "곳" : "개"
            button.addItem(withTitle:title+label("\(count)\(unit)","(\(count))"))
            return button
        }
        if !notes.isEmpty {
            markers.append(jumps(.notes,label("메모 ","Notes "),notes.count))
        }
        if !sounds.isEmpty {
            markers.append(jumps(.sound,label("소리 구간 ","Sound "),sounds.count))
            let unit = duration < 3_600_000 ? 60 : 3600
            let widestTime = (duration/1000/unit+1)*unit-1
            _ = button(remaining,remainingLabel(widestTime),#selector(playRemaining))
            remaining.image = NSImage(systemSymbolName:"play.fill",accessibilityDescription:label("재생","Play"))
            remaining.imagePosition = .imageLeading
            remaining.toolTip = label("선택 범위에서 아직 재생하지 않은 첫 소리부터 재생합니다.","Play from the first unplayed sound in the selection.")
            remaining.widthAnchor.constraint(equalToConstant:remaining.intrinsicContentSize.width).isActive = true
        }
        warning.textColor = .systemRed
        warning.font = .systemFont(ofSize:12,weight:.medium)
        warning.isHidden = true
        var gaps:[NSView] = []
        if !track.sound.gaps.isEmpty {
            let warning = jumps(.gaps,label("녹음 누락 ","Recording gaps "),track.sound.gaps.count)
            warning.controlSize = .small
            warning.toolTip = label("빨간 선은 소리가 녹음되지 않은 구간입니다.","Red lines mark gaps in the recording.")
            gaps.append(warning)
        } else if track.sound.unknownGap {
            let warning = NSTextField(labelWithString:label("녹음 누락 · 시각 불명","Recording gap · Time unknown"))
            warning.textColor = .systemRed
            warning.font = .systemFont(ofSize:12,weight:.medium)
            gaps.append(warning)
        }
        let compact = w < 800
        let separateMarkers = compact && !sounds.isEmpty
        var transport:[NSView] = [play,back,time,NSView()]
        if !separateMarkers { transport += markers }
        if !sounds.isEmpty { transport.append(remaining) }
        else if compact { transport += gaps }
        var rows = [transport]
        if separateMarkers { rows.append(markers+[NSView()]+gaps) }
        rows.append([bounds,reset,NSView(),warning]+(compact ? [] : gaps))
        if w < 720 && summary.eventLog != nil {
            rows.append([type,detail,NSView()])
            rows.append([NSView(),copy,save])
        } else {
            rows.append([type,detail,NSView(),copy,save])
        }
        let rowHeight:CGFloat = 33
        let trackY = 14+rowHeight*CGFloat(rows.count)
        let controlsHeight = trackY+63
        let h = max(0,min(w*9/16,screen.height-controlsHeight-88))
        panel.setContentSize(NSSize(width:w,height:h+controlsHeight))
        picture.frame = NSRect(x:0,y:controlsHeight,width:w,height:h)
        track.frame = NSRect(x:12,y:trackY,width:w-24,height:52)
        panel.contentView?.addSubview(picture)
        panel.contentView?.addSubview(track)
        for (index,controls) in rows.enumerated() {
            let stack = NSStackView(views:controls)
            stack.widthAnchor.constraint(equalToConstant:w-32).isActive = true
            stack.frame = NSRect(x:16,y:12+rowHeight*CGFloat(rows.count-index-1),width:w-32,height:30)
            panel.contentView?.addSubview(stack)
        }
        if !notes.isEmpty, let layer = picture.layer as? AVPlayerLayer {
            outline.wantsLayer = true
            outline.layer?.borderWidth = 3
            outline.layer?.borderColor = NSColor.systemYellow.cgColor
            caption.backgroundColor = .black.withAlphaComponent(0.85)
            caption.drawsBackground = true
            caption.textColor = .white
            caption.maximumNumberOfLines = 2
            caption.cell?.truncatesLastVisibleLine = true
            caption.preferredMaxLayoutWidth = picture.bounds.width-16
            picture.addSubview(outline)
            picture.addSubview(caption)
            ready = layer.observe(\.videoRect,options:[.new]) { [weak self] _,_ in
                DispatchQueue.main.async { self?.showNote() }
            }
        }
        playback.updated = { [weak self] in self?.refresh() }
        let generator = frameGenerator(localMovie(path),maximumSize:CGSize(width:352,height:198))
        previewTime.font = time.font
        previewTime.textColor = .white
        previewTime.backgroundColor = .black.withAlphaComponent(0.8)
        previewTime.drawsBackground = true
        previewTime.alignment = .center
        previewTime.frame = NSRect(x:44,y:4,width:88,height:20)
        preview.addSubview(previewTime)
        preview.isHidden = true
        panel.contentView?.addSubview(preview)
        track.hover = { [weak self] ms,x in
            guard let self else { return }
            if ms != nil { preview.frame = NSRect(x:max(0,min(w-176,x-76)),y:controlsHeight+2,width:176,height:99) }
            guard ms != previewAt else { return }
            previewAt = ms
            pending?.cancel()
            generator.cancelAllCGImageGeneration()
            preview.isHidden = true
            guard let ms else { return }
            pending = Task { [weak self] in
                try? await Task.sleep(for:.milliseconds(80))
                guard !Task.isCancelled else { return }
                let result = try? await generator.image(at:CMTime(value:Int64(ms),timescale:1000))
                guard !Task.isCancelled, let self else { return }
                guard let (image,_) = result else { previewAt = nil; return }
                preview.image = NSImage(cgImage:image,size:.zero)
                previewTime.stringValue = clockLabel(ms)
                preview.isHidden = false
            }
        }
        if let previous, let output = type.itemArray.first(where:{ $0.representedObject as? String == previous.kind }) {
            type.select(output)
        }
        panel.initialFirstResponder = track
        panel.center()
        changeType()
    }

    private var kind:String { type.selectedItem!.representedObject as! String }

    private func showNote() {
        guard !notes.isEmpty else { return }
        if chosenNote?.ms != track.cursor { chosenNote = nil }
        guard let note = chosenNote ?? track.currentNote,
              let r = note.rect, r.count == 4, r.allSatisfy({ (0...1).contains($0) }),
              let video = (picture.layer as? AVPlayerLayer)?.videoRect, !video.isEmpty else {
            displayedNote = nil
            outline.isHidden = true
            caption.isHidden = true
            return
        }
        let earlier = track.cursor != note.ms && (note.markedMs ?? note.ms) > note.ms
        if displayedNote?.note === note && displayedNote?.earlier == earlier && displayedNote?.video == video { return }
        displayedNote = (note,earlier,video)
        let y = picture.isFlipped ? r[1] : 1-r[1]-r[3]
        outline.frame = CGRect(x:video.minX+r[0]*video.width,y:video.minY+y*video.height,
                               width:r[2]*video.width,height:r[3]*video.height)
        outline.isHidden = earlier
        let text = note.text ?? ""
        caption.isHidden = text.isEmpty && !earlier
        if !caption.isHidden {
            caption.stringValue = earlier ? "↶ " + clockLabel(note.ms) + "   " + text : text
            caption.toolTip = text
            let size = caption.intrinsicContentSize
            let width = min(picture.bounds.width-16,ceil(size.width)+10)
            let height = ceil(size.height)+4
            let y = outline.frame.midY > picture.bounds.midY ? 8 : picture.bounds.height-8-height
            caption.frame = CGRect(x:8,y:y,width:width,height:height)
        }
    }

    @objc private func changeType() {
        playback.preview(silent:kind == "silent")
        let hasEvents = type.itemArray.contains { $0.representedObject as? String == "clip" }
        detail.stringValue = switch kind {
        case "clip": label("공유 전 메모와 앱 데이터를 확인하세요","Check notes and app data before sharing")
        case "silent": hasEvents ? label("미리보기도 무음 · 이벤트 제외","Muted preview · No events")
                                 : label("미리보기도 무음","Muted preview")
        case "audio": label("화면과 이벤트 제외","No picture or events")
        default: hasEvents ? label("이벤트 제외","Events excluded") : ""
        }
        refresh()
    }

    private func remainingLabel(_ seconds:Int) -> String {
        label("남은 소리 ","Unplayed sound ")+durationLabel(.seconds(seconds),precision:0)
    }

    private func ceilingSeconds(_ ms:Int) -> Int {
        ms > 0 ? (ms-1)/1000+1 : 0
    }

    private func missingAudio(_ progress:PlayableSound) -> String {
        progress == .none ? label("소리 재생 불가","Audio unavailable")
                          : label("일부 소리 재생 불가","Some audio unavailable")
    }

    private func soundLabel(_ span:Range<Int>) -> String {
        let progress = track.sound.playableProgress(in:span)
        let missing = track.sound.unavailable.intersects(integersIn:span)
        let status:String
        switch progress {
        case .none: return missingAudio(progress)
        case .played: status = missing ? label("재생 가능한 소리 모두 재생됨","All available audio played") : label("재생됨","Played")
        case .partial: status = label("일부만 재생","Partly played")
        case .unplayed: status = label("재생 전","Unplayed")
        }
        return missing ? status+"  ·  "+missingAudio(progress) : status
    }

    private func refresh() {
        showNote()
        let retry = playback.delay == .stalled || playback.delay == .audioStalled
        let title = playback.playing ? label("일시정지","Pause")
            : retry ? label("재시도","Retry") : label("반복 재생","Loop")
        if play.title != title { play.title = title }
        let problem = switch playback.issue {
        case .movie: label("재생할 수 없음","Playback failed")
        case .audio: label("소리 재생 불가","Audio unavailable")
        case .timing: label("소리 구간 확인 불가","Audio timing unknown")
        case nil where playback.delay == .preparing: label("재생 준비 중…","Preparing playback…")
        case nil where playback.delay == .audioStalled: label("소리 출력을 확인하세요","Check audio output")
        case nil where playback.delay == .stalled: label("재생이 멈췄습니다","Playback stalled")
        case nil where track.sound.unavailable.intersects(integersIn:track.selection):
            missingAudio(track.sound.playableProgress(in:track.selection))
        case nil: ""
        }
        if warning.stringValue != problem {
            warning.textColor = playback.issue == nil && playback.delay == .preparing ? .secondaryLabelColor : .systemRed
            warning.stringValue = problem
            warning.isHidden = problem.isEmpty
        }
        play.isEnabled = playback.issue != .movie
        back.isEnabled = play.isEnabled
        if displayedPosition != track.cursor {
            time.stringValue = label("현재 ","Position ")+clockLabel(track.cursor)
            displayedPosition = track.cursor
        }
        if displayedSelection != track.selection {
            bounds.stringValue = label("선택 ","Selection ")+clockLabel(track.start)+" – "+clockLabel(track.end)
                + " ("+durationLabel(track.end-track.start)+")"
            displayedSelection = track.selection
        }
        if !sounds.isEmpty {
            let seconds = ceilingSeconds(track.sound.remaining(in:track.selection))
            if seconds != displayedSeconds {
                remaining.title = remainingLabel(seconds)
                displayedSeconds = seconds
            }
            remaining.isEnabled = seconds > 0 && playback.canListen
        }
        track.needsDisplay = true
    }

    func menuNeedsUpdate(_ sender:NSMenu) {
        guard let menu = sender as? JumpMenu else { return }
        let header = menu.supermenu == nil ? 1 : 0
        let items = menu.items
        let building = items.count == header
        if !building && menu.source != .sound { return }
        let range = menu.indices
        let limit = 32
        let width = range.count <= limit ? 1 : max(limit,(range.count+limit-1)/limit)
        for (row,index) in stride(from:range.lowerBound,to:range.upperBound,by:width).enumerated() {
            let end = min(index+width,range.upperBound)
            let item = building ? NSMenuItem() : items[row+header]
            let group = end > index+1
            if menu.source == .notes {
                let note = notes[index]
                item.title = clockLabel(note.ms)
                if group { item.title += " – "+clockLabel(notes[end-1].ms) }
                else if let text = note.text, !text.isEmpty { item.title += "   "+text.prefix(36) }
                item.tag = index
            } else {
                let rows = menu.source == .sound ? sounds : track.sound.gaps
                let span = rows[index].lowerBound..<rows[end-1].upperBound
                var name = clockLabel(span.lowerBound)+" – "+clockLabel(span.upperBound)
                if menu.source == .sound { name += "  ·  "+soundLabel(span) }
                item.title = name
                item.tag = span.lowerBound
            }
            if building {
                if group { item.submenu = JumpMenu(menu.source,index..<end,self) }
                else {
                    item.target = self
                    item.action = menu.source == .notes ? #selector(jump(_:)) : #selector(jumpTime(_:))
                }
                menu.addItem(item)
            }
        }
    }

    @objc private func jump(_ sender:NSMenuItem) {
        chosenNote = notes[sender.tag]
        track.select(notes[sender.tag].ms)
        panel.makeFirstResponder(track)
    }
    @objc private func jumpTime(_ sender:NSMenuItem) {
        chosenNote = nil
        track.select(sender.tag)
        panel.makeFirstResponder(track)
    }
    @objc private func playRemaining() {
        guard remaining.isEnabled, let target = track.sound.next(in:track.selection) else { return }
        playback.play(at:target)
        panel.makeFirstResponder(track)
    }
    @objc private func replay() {
        playback.play(at:max(track.start,rewindNote(min(track.end,track.cursor))))
        panel.makeFirstResponder(track)
    }
    @objc private func all() { track.zoom(0,at:0); track.start = 0; track.end = track.duration; track.select(track.cursor) }
    @objc func toggle() {
        if playback.playing { playback.pause(); refresh() }
        else { playback.play() }
        panel.makeFirstResponder(track)
    }
    private var response:CheckedContinuation<Bool?,Never>?
    private func finish(_ copy:Bool?) {
        response?.resume(returning:copy)
        response = nil
    }
    @objc private func saveOffer() { finish(false) }
    @objc private func copyOffer() { finish(true) }
    func windowShouldClose(_ sender:NSWindow) -> Bool { finish(nil); return true }
    func arguments(_ output:String) -> [String] {
        [kind,input.id,String(track.start),String(track.end),output]
    }
    func choose() async -> (args:[String],path:String,copy:Bool)? {
        playback.observe()
        defer {
            pending?.cancel()
            playback.close()
            panel.orderOut(nil)
        }
        while let copy = await withCheckedContinuation({ response = $0; bringForward(panel) }) {
            playback.pause()
            refresh()
            let save = NSSavePanel()
            if kind != "clip" { save.allowedContentTypes = kind == "audio" ? [.wav] : [.mpeg4Movie] }
            let name = URL(fileURLWithPath:input.id).deletingPathExtension().lastPathComponent
            save.nameFieldStringValue = name+"-clip"+(kind=="audio" ? ".wav" : kind=="clip" ? "" : ".mp4")
            save.title = kind=="clip" ? label("새 폴더에 저장","Save to New Folder") : label("새 파일로 저장","Save New File")
            if await save.beginSheetModal(for:panel) == .OK, let path = save.url?.path {
                return (arguments(path),path,copy)
            }
        }
        return nil
    }
}
