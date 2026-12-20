import AppKit
import AVFoundation
import UniformTypeIdentifiers

struct Recent: Decodable {
    let id:String
    let durationMs:Int?
    let scope:String?
    let previewMs:Int?
    let levels:[Int?]?

    @MainActor func thumbnail(in root:URL) async -> NSImage? {
        guard let previewMs else { return nil }
        let url = root.appendingPathComponent(id).appendingPathComponent("recording.mp4")
        let source = AVAssetImageGenerator(asset:localMovie(url.path))
        source.maximumSize = CGSize(width:144,height:80)
        source.appliesPreferredTrackTransform = true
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
    enum Source { case notes, sound }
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
    private var notes:[Tick] { track.notes }
    private let sounds:[Range<Int>]
    private var chosenNote:Tick?
    private let outline = NSView()
    private let caption = NSTextField(labelWithString:"")
    private var ready:NSKeyValueObservation?
    private let player:AVPlayer
    private let preview = NSImageView()
    private var pending:Task<Void,Never>?
    private let time = NSTextField(labelWithString:"")
    private let detail = NSTextField(labelWithString:"")
    private let play = NSButton()
    private var playing = false
    private let id:String

    init?(_ summary:Response) {
        guard let duration = summary.durationMs, duration > 0, let path = summary.video, let id = summary.id else { return nil }
        self.id = id
        let sound = summary.microphone == true
        sounds = sound ? (summary.soundMs ?? []).compactMap { pair in
            guard pair.count == 2, 0 <= pair[0], pair[0] < pair[1], pair[1] <= duration else { return nil }
            return pair[0]..<pair[1]
        } : []
        track = Track(summary,duration)
        player = AVPlayer(playerItem:AVPlayerItem(asset:localMovie(path)))
        let screen = NSScreen.main?.visibleFrame.size ?? CGSize(width:800,height:600)
        let w = min(800,screen.width-48), h = min(w*9/16,screen.height-264)
        panel = NSPanel(contentRect:NSRect(x:0,y:0,width:w,height:h+176),styleMask:[.titled,.closable],backing:.buffered,defer:false)
        super.init()
        panel.title = URL(fileURLWithPath:id).lastPathComponent
        panel.delegate = self
        panel.isReleasedWhenClosed = false
        panel.hidesOnDeactivate = false
        picture.wantsLayer = true
        picture.layer = AVPlayerLayer(player:player)
        track.toolTip = label("두 손가락으로 확대 · 좌우 스크롤로 이동 · I와 O로 구간 설정","Pinch to zoom · Scroll sideways to pan · I and O set bounds")
        track.baseHint = track.toolTip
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
        var controls:[NSView] = [play,time,NSView()]
        func jumps(_ source:JumpMenu.Source,_ title:String,_ count:Int) {
            let button = NSPopUpButton(frame:.zero,pullsDown:true)
            button.menu = JumpMenu(source,0..<count,self)
            button.addItem(withTitle:title+String(count))
            controls.append(button)
        }
        if !notes.isEmpty {
            jumps(.notes,label("메모 ","Notes "),notes.count)
            let back = button(NSButton(),"",#selector(replay))
            back.image = NSImage(systemSymbolName:"gobackward.5",accessibilityDescription:label("5초 전부터 재생","Play from 5 seconds earlier"))
            back.toolTip = label("5초 전부터 재생","Play from 5 seconds earlier")
            controls.append(back)
        }
        if !sounds.isEmpty { jumps(.sound,label("소리 ","Sound "),sounds.count) }
        let transport = row(controls+[reset],77)
        let actions = row([type,NSView(),copy,save],12)
        detail.frame = NSRect(x:18,y:50,width:w-36,height:20)
        for view in [picture,track,transport,detail,actions] { panel.contentView?.addSubview(view) }
        if !notes.isEmpty, let layer = picture.layer as? AVPlayerLayer {
            outline.wantsLayer = true
            outline.layer?.borderWidth = 3
            outline.layer?.borderColor = NSColor.systemYellow.cgColor
            caption.backgroundColor = .black.withAlphaComponent(0.85)
            caption.drawsBackground = true
            caption.textColor = .white
            caption.maximumNumberOfLines = 2
            picture.addSubview(outline)
            picture.addSubview(caption)
            ready = layer.observe(\.videoRect,options:[.new]) { [weak self] _,_ in
                DispatchQueue.main.async { self?.showNote() }
            }
        }
        track.changed = { [weak self] in self?.seek() }
        let generator = AVAssetImageGenerator(asset:localMovie(path))
        generator.appliesPreferredTrackTransform = true
        generator.maximumSize = CGSize(width:352,height:198)
        preview.isHidden = true
        panel.contentView?.addSubview(preview)
        track.hover = { [weak self] ms,x in
            guard let self else { return }
            pending?.cancel()
            generator.cancelAllCGImageGeneration()
            preview.isHidden = true
            guard let ms else { return }
            pending = Task { [weak self] in
                try? await Task.sleep(for:.milliseconds(80))
                guard !Task.isCancelled, let (image,_) = try? await generator.image(at:CMTime(value:Int64(ms),timescale:1000)),
                    !Task.isCancelled, let self else { return }
                preview.image = NSImage(cgImage:image,size:.zero)
                preview.frame = NSRect(x:max(0,min(w-176,x-76)),y:178,width:176,height:99)
                preview.isHidden = false
            }
        }
        if let focus = summary.focusMs { track.select(focus) }
        panel.initialFirstResponder = track
        panel.center()
        refresh()
    }

    private var kind:String { type.selectedItem!.representedObject as! String }
    private func stamp(_ ms:Int) -> CMTime { CMTime(value:Int64(ms),timescale:1000) }

    private func showNote() {
        guard !notes.isEmpty else { return }
        outline.isHidden = true
        caption.isHidden = true
        if chosenNote?.ms != track.cursor { chosenNote = nil }
        guard let note = chosenNote ?? track.currentNote,
              track.cursor == note.ms || track.cursor < (note.untilMs ?? note.ms),
              let r = note.rect, r.count == 4, r.allSatisfy({ (0...1).contains($0) }),
              let video = (picture.layer as? AVPlayerLayer)?.videoRect, !video.isEmpty else { return }
        let y = picture.isFlipped ? r[1] : 1-r[1]-r[3]
        outline.frame = CGRect(x:video.minX+r[0]*video.width,y:video.minY+y*video.height,
                               width:r[2]*video.width,height:r[3]*video.height)
        let earlier = track.cursor != note.ms && (note.markedMs ?? note.ms) > note.ms
        outline.isHidden = earlier
        let text = note.text ?? ""
        if !text.isEmpty || earlier {
            caption.stringValue = earlier ? "↶ " + clockLabel(note.ms) + "   " + text : text
            caption.toolTip = text
            caption.sizeToFit()
            caption.frame = CGRect(x:8,y:outline.frame.midY > picture.bounds.midY ? 8 : picture.bounds.height-32,
                                   width:min(picture.bounds.width-16,caption.frame.width+10),height:24)
            caption.isHidden = false
        }
    }

    @objc private func refresh() {
        showNote()
        player.isMuted = kind == "silent"
        play.title = playing ? label("정지","Pause") : label("반복 재생","Loop")
        time.stringValue = "\(clockLabel(track.cursor))   ·   \(clockLabel(track.start)) – \(clockLabel(track.end))   (\(clockLabel(track.end-track.start)))"
        detail.stringValue = switch kind {
        case "audio": label("소리만 저장합니다. 화면과 조작 기록은 제외합니다.","Only audio will be saved. No picture or events.")
        case "clip": label("소스 앱이 보낸 데이터도 포함됩니다. 저장한 조작 기록을 검토하세요.","Includes event data supplied by other apps. Review it before sharing.")
        default: label("조작 기록 제외","Events excluded")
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
    func menuNeedsUpdate(_ sender:NSMenu) {
        guard let menu = sender as? JumpMenu else { return }
        let root = menu.supermenu == nil
        if menu.numberOfItems > (root ? 1 : 0) { return }
        let range = menu.indices
        let limit = 32
        let width = range.count <= limit ? 1 : max(limit,(range.count+limit-1)/limit)
        for index in stride(from:range.lowerBound,to:range.upperBound,by:width) {
            let end = min(index+width,range.upperBound)
            let item = NSMenuItem()
            if end > index+1 {
                let first = menu.source == .notes ? notes[index].ms : sounds[index].lowerBound
                let last = menu.source == .notes ? notes[end-1].ms : sounds[end-1].upperBound
                item.title = clockLabel(first)+" – "+clockLabel(last)
                item.submenu = JumpMenu(menu.source,index..<end,self)
            } else {
                item.tag = index
                item.target = self
                switch menu.source {
                case .notes:
                    let note = notes[index]
                    let text = note.text?.prefix(36) ?? ""
                    item.title = clockLabel(note.ms)+(text.isEmpty ? "" : "   "+text)
                    item.action = #selector(jump(_:))
                case .sound:
                    let sound = sounds[index]
                    item.title = clockLabel(sound.lowerBound)+" – "+clockLabel(sound.upperBound)
                    item.action = #selector(jumpSound(_:))
                }
            }
            menu.addItem(item)
        }
    }

    @objc private func jump(_ sender:NSMenuItem) {
        chosenNote = notes[sender.tag]
        track.select(notes[sender.tag].ms)
        panel.makeFirstResponder(track)
    }
    @objc private func jumpSound(_ sender:NSMenuItem) {
        chosenNote = nil
        track.select(sounds[sender.tag].lowerBound)
        panel.makeFirstResponder(track)
    }
    @objc private func replay() {
        let ms = max(track.start,rewindNote(min(track.end,track.cursor)))
        track.select(ms)
        toggle()
    }
    @objc private func all() { track.zoom(0,at:0); track.start = 0; track.end = track.duration; track.select(0) }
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
    private var response:CheckedContinuation<Bool?,Never>?
    private func finish(_ copy:Bool?) {
        response?.resume(returning:copy)
        response = nil
    }
    @objc private func saveOffer() { finish(false) }
    @objc private func copyOffer() { finish(true) }
    func windowShouldClose(_ sender:NSWindow) -> Bool { finish(nil); return true }
    func arguments(_ output:String) -> [String] {
        [kind,id,String(track.start),String(track.end),output]
    }
    func choose() async -> (args:[String],path:String,copy:Bool)? {
        NSApp.activate(ignoringOtherApps:true)
        let timer = Timer(timeInterval:0.06,repeats:true) { [weak self] _ in MainActor.assumeIsolated { self?.advance() } }
        RunLoop.main.add(timer,forMode:.common)
        defer {
            timer.invalidate()
            pending?.cancel()
            player.pause()
            panel.orderOut(nil)
        }
        while let copy = await withCheckedContinuation({ response = $0; panel.makeKeyAndOrderFront(nil) }) {
            playing = false
            player.pause()
            refresh()
            let save = NSSavePanel()
            if kind != "clip" { save.allowedContentTypes = kind == "audio" ? [.wav] : [.mpeg4Movie] }
            let name = URL(fileURLWithPath:id).deletingPathExtension().lastPathComponent
            save.nameFieldStringValue = name+"-clip"+(kind=="audio" ? ".wav" : kind=="clip" ? "" : ".mp4")
            save.title = kind=="clip" ? label("새 폴더에 저장","Save to New Folder") : label("새 파일로 저장","Save New File")
            if await save.beginSheetModal(for:panel) == .OK, let path = save.url?.path {
                return (arguments(path),path,copy)
            }
        }
        return nil
    }
}
