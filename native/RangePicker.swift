import AppKit
import AVFoundation
import UniformTypeIdentifiers

struct Tick: Decodable {
    let ms:Int
    let kind:String
}

struct Recent: Decodable {
    let id:String
    let durationMs:Int?
}

private func clockLabel(_ ms:Int) -> String {
    String(format:"%d:%02d.%03d",ms/60000,ms/1000%60,ms%1000)
}

@MainActor final class Track: NSView {
    let duration:Int
    var start = 0
    var end:Int
    var cursor = 0
    var changed:(()->Void)?
    private let ticks:[Tick]
    private let step:Int
    private let levels:[Int?]
    private let changes:[[Int]]
    private var handle = 0
    override var acceptsFirstResponder:Bool { true }

    init(_ summary:Response,_ duration:Int) {
        self.duration = duration
        end = duration
        ticks = summary.ticks ?? []
        step = summary.intervalMs ?? 1000
        levels = summary.levels ?? []
        changes = summary.changes ?? []
        super.init(frame:.zero)
        setAccessibilityLabel(label("구간 선택. I로 시작, O로 끝 설정","Selection. I sets start, O sets end"))
    }

    required init?(coder:NSCoder) { nil }

    private func x(_ ms:Int) -> CGFloat { 8 + CGFloat(ms)/CGFloat(duration)*(bounds.width-16) }

    override func draw(_ rect:NSRect) {
        NSColor.controlAccentColor.withAlphaComponent(0.1).setFill()
        NSRect(x:x(start),y:0,width:x(end)-x(start),height:bounds.height).fill()
        NSColor.secondaryLabelColor.setFill()
        for (i,db) in levels.enumerated() {
            guard let db else { continue }
            let h = max(1,min(26,26*CGFloat(pow(10,Double(db)/40))))
            NSRect(x:x(i*step),y:37-h/2,width:max(1,x(min(duration,(i+1)*step))-x(i*step)-1),height:h).fill()
        }
        NSColor.tertiaryLabelColor.setFill()
        for change in changes where change.count == 2 {
            NSRect(x:x(change[0]),y:1,width:1,height:5).fill()
        }
        NSColor.controlAccentColor.setFill()
        for tick in ticks {
            let point = x(tick.ms)
            if tick.kind == "drag" { NSRect(x:point,y:13,width:2,height:4).fill() }
            else { NSBezierPath(ovalIn:NSRect(x:point-2.5,y:12,width:5,height:5)).fill() }
        }
        for ms in [start,end] { NSBezierPath(roundedRect:NSRect(x:x(ms)-4,y:0,width:8,height:bounds.height),xRadius:3,yRadius:3).fill() }
        NSColor.labelColor.setFill()
        NSRect(x:x(cursor)-0.8,y:0,width:1.6,height:bounds.height).fill()
    }

    override func mouseDown(with event:NSEvent) {
        window?.makeFirstResponder(self)
        let p = convert(event.locationInWindow,from:nil)
        let a = abs(x(start)-p.x), b = abs(x(end)-p.x)
        handle = min(a,b) <= 8 ? (a < b ? -1 : 1) : 0
        if handle == 0 && abs(p.y-15) < 7,
           let tick = ticks.min(by:{abs(x($0.ms)-p.x)<abs(x($1.ms)-p.x)}), abs(x(tick.ms)-p.x) <= 7 {
            select(tick.ms)
        } else { mouseDragged(with:event) }
    }

    override func mouseDragged(with event:NSEvent) {
        let p = convert(event.locationInWindow,from:nil)
        let ms = Int(((p.x-8)/(bounds.width-16)*CGFloat(duration)).rounded())
        select(ms,handle)
    }

    func select(_ ms:Int,_ edge:Int = 0) {
        if edge < 0 { start = min(end-1,max(0,ms)); cursor = start }
        else if edge > 0 { end = max(start+1,min(duration,ms)); cursor = end-1 }
        else { cursor = min(duration-1,max(0,ms)) }
        needsDisplay = true
        changed?()
    }

    override func keyDown(with event:NSEvent) {
        switch event.keyCode {
        case 123,124:
            let edge = event.modifierFlags.contains(.option) ? -1 : event.modifierFlags.contains(.shift) ? 1 : 0
            select((edge < 0 ? start : edge > 0 ? end : cursor)+(event.keyCode == 123 ? -100 : 100),edge)
        case 34: select(cursor,-1)
        case 31: select(cursor+1,1)
        default: super.keyDown(with:event)
        }
    }
}

@MainActor final class Picture: NSView {
    let video = AVPlayerLayer()
    private let cover = CALayer()
    private var origin:CGPoint?
    var changed:(()->Void)?
    var mask:CGRect? {
        didSet {
            CATransaction.begin()
            CATransaction.setDisableActions(true)
            cover.isHidden = mask == nil
            if let mask { cover.frame = mask }
            CATransaction.commit()
            changed?()
        }
    }

    override init(frame:NSRect) {
        super.init(frame:frame)
        wantsLayer = true
        layer?.backgroundColor = NSColor.black.cgColor
        layer?.addSublayer(video)
        cover.backgroundColor = NSColor.black.cgColor
        cover.isHidden = true
        layer?.addSublayer(cover)
    }
    required init?(coder:NSCoder) { nil }

    override func layout() { super.layout(); video.frame = bounds }

    override func mouseDown(with event:NSEvent) {
        let p = convert(event.locationInWindow,from:nil)
        origin = video.videoRect.contains(p) ? p : nil
    }
    override func mouseDragged(with event:NSEvent) {
        guard let origin else { return }
        let p = convert(event.locationInWindow,from:nil)
        let box = CGRect(x:min(p.x,origin.x),y:min(p.y,origin.y),width:abs(p.x-origin.x),height:abs(p.y-origin.y)).intersection(video.videoRect)
        if box.width >= 3 && box.height >= 3 { mask = box }
    }
    var coordinates:String? {
        let area = video.videoRect
        guard let box = mask, area.width > 0, area.height > 0 else { return nil }
        return [(box.minX-area.minX)/area.width,(area.maxY-box.maxY)/area.height,box.width/area.width,box.height/area.height].map { String(Double($0)) }.joined(separator:",")
    }
}

@MainActor final class RangePicker: NSObject, NSWindowDelegate {
    let track:Track
    let picture = Picture()
    let type = NSPopUpButton()
    let panel:NSPanel
    private let player:AVPlayer
    private let time = NSTextField(labelWithString:"")
    private let detail = NSTextField(labelWithString:"")
    private let play = NSButton()
    private let clear = NSButton()
    private var playing = false
    private let id:String

    init?(_ summary:Response) {
        guard let duration = summary.durationMs, duration > 0, let path = summary.video, let id = summary.id else { return nil }
        self.id = id
        let sound = summary.microphone == true
        track = Track(summary,duration)
        player = AVPlayer(playerItem:AVPlayerItem(asset:localMovie(path)))
        let screen = NSScreen.main?.visibleFrame.size ?? CGSize(width:800,height:600)
        let w = min(800,screen.width-48), h = min(w*9/16,screen.height-264)
        panel = NSPanel(contentRect:NSRect(x:0,y:0,width:w,height:h+176),styleMask:[.titled,.closable],backing:.buffered,defer:false)
        super.init()
        type.autoenablesItems = false
        panel.title = URL(fileURLWithPath:path).lastPathComponent == "recording.mp4" ? id : URL(fileURLWithPath:path).lastPathComponent
        panel.delegate = self
        panel.isReleasedWhenClosed = false
        panel.hidesOnDeactivate = false
        picture.video.player = player
        track.toolTip = label("클릭으로 이동 · I와 O로 구간 설정 · 방향키로 0.1초씩 이동","Click to seek · I and O set bounds · Arrows step 0.1 s")
        picture.frame = NSRect(x:0,y:176,width:w,height:h)
        track.frame = NSRect(x:12,y:113,width:w-24,height:52)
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
        _ = button(clear,label("가림 지우기","Clear Mask"),#selector(unmask))
        time.font = .monospacedDigitSystemFont(ofSize:12,weight:.regular)
        detail.font = .systemFont(ofSize:12)
        detail.textColor = .secondaryLabelColor
        for (key,title) in [("video",sound ? label("영상과 소리","Video + Sound") : label("영상","Video")),("silent",label("무음 영상","Silent Video")),("audio",label("소리만","Audio Only")),("clip",label("영상과 조작 기록","Movie + Events"))] {
            if !sound && (key=="silent" || key=="audio") || key=="clip" && summary.eventLog == nil { continue }
            type.addItem(withTitle:title)
            type.lastItem?.representedObject = key
        }
        type.target = self
        type.action = #selector(refresh)
        func row(_ controls:[NSView],_ y:CGFloat) -> NSStackView {
            let stack = NSStackView(views:controls)
            stack.widthAnchor.constraint(equalToConstant:w-32).isActive = true
            stack.frame = NSRect(x:16,y:y,width:w-32,height:30)
            return stack
        }
        let transport = row([play,time,NSView(),reset,clear],77)
        let actions = row([type,NSView(),copy,save],12)
        detail.frame = NSRect(x:18,y:50,width:w-36,height:20)
        for view in [picture,track,transport,detail,actions] { panel.contentView?.addSubview(view) }
        track.changed = { [weak self] in self?.seek() }
        picture.changed = { [weak self] in self?.refresh() }
        panel.initialFirstResponder = track
        panel.center()
        refresh()
    }

    private var kind:String { type.selectedItem!.representedObject as! String }
    private func stamp(_ ms:Int) -> CMTime { CMTime(value:Int64(ms),timescale:1000) }

    @objc private func refresh() {
        if picture.mask != nil && ["clip","audio"].contains(kind) { type.selectItem(at:0) }
        for item in type.itemArray {
            item.isEnabled = picture.mask == nil || !["clip","audio"].contains(item.representedObject as? String ?? "")
        }
        player.isMuted = kind == "silent"
        clear.isHidden = picture.mask == nil
        play.title = playing ? label("정지","Pause") : label("반복 재생","Loop")
        time.stringValue = "\(clockLabel(track.cursor))   ·   \(clockLabel(track.start)) – \(clockLabel(track.end))   (\(clockLabel(track.end-track.start)))"
        detail.stringValue = switch kind {
        case "audio": label("소리만 저장합니다. 화면과 조작 기록은 제외합니다.","Only audio will be saved. No picture or events.")
        case "clip": label("소스 앱이 보낸 데이터도 포함됩니다. 저장한 조작 기록을 검토하세요.","Includes event data supplied by other apps. Review it before sharing.")
        default: picture.mask == nil ? label("조작 기록 제외 · 영상 위를 드래그해 가릴 영역 선택","Events excluded · Drag on the video to hide an area.") : label("선택 영역을 전체 구간에서 가립니다. 조작 기록은 제외합니다.","A fixed rectangle covers the whole excerpt. Events are excluded.")
        }
        track.needsDisplay = true
    }

    private func seek() {
        player.currentItem?.forwardPlaybackEndTime = .invalid
        playing = false
        player.pause()
        player.seek(to:stamp(track.cursor),toleranceBefore:.zero,toleranceAfter:.zero)
        refresh()
    }
    @objc private func all() { track.start = 0; track.end = track.duration; track.select(0) }
    @objc private func unmask() { picture.mask = nil }
    @objc func toggle() {
        playing.toggle()
        if playing {
            player.currentItem?.forwardPlaybackEndTime = stamp(track.end)
            if !(track.start..<track.end).contains(track.cursor) || track.cursor == track.end-1 { restart() }
            else { player.play() }
        } else { player.pause() }
        panel.makeFirstResponder(track)
        refresh()
    }
    private func restart() {
        player.seek(to:stamp(track.start),toleranceBefore:.zero,toleranceAfter:.zero)
        player.play()
    }
    private func advance() {
        guard playing else { return }
        let ms = player.currentTime().seconds*1000
        guard ms.isFinite else { return }
        if Int(ms) >= track.end-1 { restart(); return }
        track.cursor = max(0,Int(ms))
        refresh()
    }
    @objc private func saveOffer() { NSApp.stopModal(withCode:.OK) }
    @objc private func copyOffer() { NSApp.stopModal(withCode:.alertSecondButtonReturn) }
    func windowShouldClose(_ sender:NSWindow) -> Bool { NSApp.stopModal(withCode:.cancel); return true }
    func arguments(_ output:String) -> [String]? {
        var args = [kind,id,String(track.start),String(track.end),output]
        if picture.mask != nil {
            guard let rect = picture.coordinates, ["video","silent"].contains(kind) else { return nil }
            args += ["--mask",rect]
        }
        return args
    }
    func choose() -> (args:[String],path:String,copy:Bool)? {
        NSApp.activate(ignoringOtherApps:true)
        let timer = Timer(timeInterval:0.06,repeats:true) { [weak self] _ in MainActor.assumeIsolated { self?.advance() } }
        RunLoop.main.add(timer,forMode:.modalPanel)
        let result = NSApp.runModal(for:panel)
        timer.invalidate()
        player.pause()
        panel.orderOut(nil)
        guard [.OK,.alertSecondButtonReturn].contains(result) else { return nil }
        let save = NSSavePanel()
        if kind != "clip" { save.allowedContentTypes = kind == "audio" ? [.wav] : [.mpeg4Movie] }
        let name = URL(fileURLWithPath:id).deletingPathExtension().lastPathComponent
        save.nameFieldStringValue = name+"-clip"+(kind=="audio" ? ".wav" : kind=="clip" ? "" : ".mp4")
        save.title = kind=="clip" ? label("새 폴더에 저장","Save to New Folder") : label("새 파일로 저장","Save New File")
        guard save.runModal() == .OK, let path = save.url?.path, let args = arguments(path) else { return nil }
        return (args,path,result == .alertSecondButtonReturn)
    }
}
