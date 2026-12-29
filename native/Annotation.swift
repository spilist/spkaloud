import AppKit

struct Annotation: Encodable {
    let ms:Int
    let markedMs:Int
    let untilMs:Int
    let rect:[Int]
    let text:String

    static func emit(_ note:Annotation?, otherwise:String = "cancelled") {
        defer { fflush(stdout) }
        guard let note else { print("annotation",otherwise); return }
        guard let json = try? JSONEncoder().encode(note) else { print("annotation failed"); return }
        print("annotation",String(decoding:json,as:UTF8.self))
    }
}

@MainActor final class AnnotationView: NSView, NSTextFieldDelegate {
    override func acceptsFirstMouse(for event:NSEvent?) -> Bool { true }
    override func rightMouseDown(with event:NSEvent) { close(nil) }
    override func keyDown(with event:NSEvent) {
        switch event.keyCode {
        case 53: close(nil)
        case 123: step(-1)
        case 124: step(1)
        default: super.keyDown(with:event)
        }
    }
    override var isFlipped:Bool { true }
    override var acceptsFirstResponder:Bool { true }
    private let image:NSImage
    private let history:[EarlierFrame]
    private var selected:Int
    private var earlier:NSImage?
    private let status:String
    private let selecting:Bool
    private let left = NSButton()
    private let right = NSButton()
    private let ms:Int
    private let opened:Double
    private var previous:NSRunningApplication?
    private var panel:RegionPanel?
    var keyEvent:(() -> NSEvent?)? = { NSApp.currentEvent }
    private var start:CGPoint?
    private var box = CGRect.zero
    private let field = NSTextField()
    private let hint = NSTextField(labelWithString:"")
    private var completion:((Annotation?) -> Void)?

    static var display:NSScreen? {
        NSScreen.screens.first { $0.frame.contains(NSEvent.mouseLocation) } ?? NSScreen.main
    }

    init(_ frame:CGImage, on screen:NSScreen, ms:Int, opened:Double = ProcessInfo.processInfo.systemUptime, history:[EarlierFrame] = [], status:String, selecting:Bool = false) {
        self.selecting = selecting
        self.opened = opened
        self.history = history
        self.selected = history.count
        self.status = status
        self.ms = ms
        let area = screen.frame
        let scale = min(area.width/CGFloat(frame.width),area.height/CGFloat(frame.height))
        let size = CGSize(width:CGFloat(frame.width)*scale,height:CGFloat(frame.height)*scale)
        image = NSImage(cgImage:frame,size:size)
        super.init(frame:CGRect(origin:.zero,size:size))
        let panel = RegionPanel(contentRect:area,styleMask:[.borderless],backing:.buffered,defer:false)
        self.panel = panel
        panel.level = .screenSaver
        panel.collectionBehavior = [.canJoinAllSpaces,.fullScreenAuxiliary]
        panel.backgroundColor = .black
        panel.hidesOnDeactivate = false
        panel.animationBehavior = .none
        panel.contentView?.addSubview(self)
        setFrameOrigin(CGPoint(x:(area.width-size.width)/2,y:(area.height-size.height)/2))
        hint.backgroundColor = .black.withAlphaComponent(0.78)
        hint.textColor = .white
        hint.drawsBackground = true
        hint.alignment = .center
        addSubview(hint)
        if !history.isEmpty {
            for (button,title,direction) in [(left,"←",-1),(right,"→",1)] {
                button.title = title
                button.tag = direction
                button.bezelStyle = .rounded
                button.target = self
                button.action = #selector(moveFrame(_:))
                button.setAccessibilityLabel(direction < 0 ? label("직전 장면","Earlier scene") : label("다음 장면","Later scene"))
                addSubview(button)
            }
        }
        updateHint()
        field.placeholderString = label("메모 없이도 ↩ 저장 · ⇧↩ 줄바꿈 · Esc 취소","Optional note · ↩ Save · ⇧↩ Newline · Esc Cancel")
        field.delegate = self
        field.isHidden = true
        field.usesSingleLineMode = false
        field.lineBreakMode = .byWordWrapping
        field.maximumNumberOfLines = 3
        field.bezelStyle = .roundedBezel
        field.font = .systemFont(ofSize:14)
        field.focusRingType = .none
        addSubview(field)
    }

    required init?(coder:NSCoder) { nil }

    func show(present:@MainActor (NSPanel) -> Void = { bringForward($0) },_ completion:@escaping (Annotation?) -> Void) {
        self.completion = completion
        previous = NSWorkspace.shared.frontmostApplication
        NotificationCenter.default.addObserver(self,selector:#selector(cancelOperation(_:)),name:NSApplication.didChangeScreenParametersNotification,object:nil)
        present(panel!)
        panel?.makeFirstResponder(self)
    }

    private var stamp:Int { selected == history.count ? ms : history[selected].ms }

    private func updateHint() {
        var parts:[String] = []
        if !history.isEmpty {
            let scene = selected == history.count ? label("지금","Now") : durationLabel(.milliseconds(ms-stamp),precision:1)+label(" 전"," ago")
            parts.append(scene)
        }
        parts.append(selecting ? label("드래그로 검토 영역 선택 · Esc 취소","Drag to select the review area · Esc cancels")
                               : label("드래그로 표시 · Esc 취소","Drag to mark · Esc cancels"))
        if !status.isEmpty { parts.append(status) }
        hint.stringValue = parts.joined(separator:"   ·   ")
        hint.sizeToFit()
        let width = min(max(1,bounds.width-104),hint.frame.width+24)
        hint.frame = CGRect(x:(bounds.width-width)/2,y:max(0,bounds.height-58),width:width,height:32)
        left.frame = CGRect(x:hint.frame.minX-46,y:hint.frame.minY,width:44,height:32)
        right.frame = CGRect(x:hint.frame.maxX+2,y:hint.frame.minY,width:44,height:32)
        left.isEnabled = selected>0
        right.isEnabled = selected<history.count
        for view in [hint,left,right] { view.isHidden = false }
    }

    @objc private func moveFrame(_ sender:NSButton) { step(sender.tag) }

    private func step(_ delta:Int) {
        let next = selected+delta
        guard start == nil, box.isEmpty, (0...history.count).contains(next) else { return }
        if next == history.count { earlier = nil }
        else {
            guard let frame = NSImage(data:history[next].jpeg) else { NSSound.beep(); return }
            earlier = frame
        }
        selected = next
        updateHint()
        needsDisplay = true
        window?.makeFirstResponder(self)
    }

    override func resetCursorRects() { addCursorRect(bounds,cursor:.crosshair) }
    override func draw(_ rect:NSRect) {
        (earlier ?? image).draw(in:bounds,from:.zero,operation:.copy,fraction:1,respectFlipped:true,hints:nil)
        let dim = NSBezierPath(rect:bounds)
        dim.windingRule = .evenOdd
        if !box.isEmpty { dim.append(NSBezierPath(rect:box)) }
        NSColor.black.withAlphaComponent(box.isEmpty ? 0.22 : 0.43).setFill()
        dim.fill()
        guard !box.isEmpty else { return }
        let path = NSBezierPath(rect:box)
        NSColor.white.setStroke()
        path.lineWidth = 2
        path.stroke()
    }

    override func mouseDown(with event:NSEvent) {
        start = convert(event.locationInWindow,from:nil)
        window?.makeFirstResponder(self)
        field.isHidden = true
        for view in [hint,left,right] { view.isHidden = true }
        box = .zero
        needsDisplay = true
    }

    override func mouseDragged(with event:NSEvent) {
        guard let start else { return }
        let p = convert(event.locationInWindow,from:nil)
        box = CGRect(x:start.x,y:start.y,width:p.x-start.x,height:p.y-start.y).standardized.intersection(bounds)
        needsDisplay = true
    }

    override func mouseUp(with event:NSEvent) {
        guard start != nil else { return }
        mouseDragged(with:event)
        start = nil
        guard box.width >= 3, box.height >= 3 else {
            updateHint()
            box = .zero
            return
        }
        if selecting { finish(""); return }
        let width = min(310,bounds.width)
        let height:CGFloat = 72
        let x = box.maxX+8+width <= bounds.width ? box.maxX+8 : max(0,min(box.minX,bounds.width-width))
        let y = x > box.maxX ? box.minY : box.maxY+8+height <= bounds.height ? box.maxY+8 : box.minY-height
        field.frame = CGRect(x:x,y:max(0,min(y,bounds.height-height)),width:width,height:height)
        field.isHidden = false
        window?.makeFirstResponder(field)
    }

    override func cancelOperation(_ sender:Any?) { close(nil) }

    func control(_ control:NSControl,textView:NSTextView,doCommandBy command:Selector) -> Bool {
        switch command {
        case #selector(cancelOperation(_:)): close(nil)
        case #selector(insertNewlineIgnoringFieldEditor(_:)):
            guard !field.isHidden else { return false }
            textView.insertNewlineIgnoringFieldEditor(nil)
            return true
        case #selector(insertNewline(_:)):
            guard !field.isHidden else { return false }
            if keyEvent?()?.modifierFlags.contains(.shift) == true {
                textView.insertNewlineIgnoringFieldEditor(nil)
                return true
            }
            let text = textView.string.trimmingCharacters(in:.whitespacesAndNewlines)
            guard text.utf8.count <= 4096 else {
                hint.stringValue = label("메모를 줄여 주세요 (4 KB)","Shorten the note (4 KB)")
                hint.isHidden = false
                return true
            }
            finish(text)
        default: return false
        }
        return true
    }

    private func finish(_ text:String) {
        func unit(_ n:CGFloat,_ total:CGFloat) -> Int { Int((10000*n/total).rounded()) }
        let x = unit(box.minX,bounds.width), y = unit(box.minY,bounds.height)
        let w = unit(box.maxX,bounds.width)-x, h = unit(box.maxY,bounds.height)-y
        guard w > 0, h > 0 else { close(nil); return }
        let elapsed = Int((ProcessInfo.processInfo.systemUptime-opened)*1000)
        close(Annotation(ms:stamp,markedMs:ms,untilMs:ms+elapsed,rect:[x,y,w,h],text:text))
    }

    func close(_ result:Annotation?) {
        guard let done = completion else { return }
        completion = nil
        NotificationCenter.default.removeObserver(self)
        let visible = panel?.isVisible == true
        panel?.orderOut(nil)
        panel = nil
        if visible { previous?.activate() }
        done(result)
    }
}
