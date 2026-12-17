import AppKit
import ScreenCaptureKit

struct Annotation: Encodable {
    let ms:Int
    let rect:[Int]
    let text:String

    func emit() {
        guard let json = try? JSONEncoder().encode(self) else { return }
        print("annotation",String(decoding:json,as:UTF8.self))
        fflush(stdout)
    }
}

@MainActor final class AnnotationView: NSView, NSTextFieldDelegate {
    override func acceptsFirstMouse(for event:NSEvent?) -> Bool { true }
    override func rightMouseDown(with event:NSEvent) { close(nil) }
    override func keyDown(with event:NSEvent) {
        if event.keyCode == 53 { close(nil) } else { super.keyDown(with:event) }
    }
    override var isFlipped:Bool { true }
    override var acceptsFirstResponder:Bool { true }
    private let image:NSImage
    private let ms:Int
    private var previous:NSRunningApplication?
    private var panel:RegionPanel?
    private var start:CGPoint?
    private var box = CGRect.zero
    private let field = NSTextField()
    private let hint = NSTextField(labelWithString:"")
    private var completion:((Annotation?) -> Void)?

    static var display:NSScreen? {
        NSScreen.screens.first { $0.frame.contains(NSEvent.mouseLocation) } ?? NSScreen.main
    }

    init(_ frame:CGImage, on screen:NSScreen, ms:Int, status:String) {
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
        hint.stringValue = label("드래그로 표시 · Esc 취소","Drag to mark · Esc cancels") + "   ·   " + status
        hint.backgroundColor = .black.withAlphaComponent(0.78)
        hint.textColor = .white
        hint.drawsBackground = true
        hint.alignment = .center
        hint.sizeToFit()
        let width = min(bounds.width,hint.frame.width+24)
        hint.frame = CGRect(x:(bounds.width-width)/2,y:max(0,bounds.height-58),width:width,height:32)
        addSubview(hint)
        field.placeholderString = label("메모 없이도 ↩ 저장 · Esc 취소","Optional note · ↩ Save · Esc Cancel")
        field.delegate = self
        field.isHidden = true
        field.usesSingleLineMode = true
        addSubview(field)
    }

    required init?(coder:NSCoder) { nil }

    func show(present:@MainActor (NSPanel) -> Void = {
        NSApp.activate(ignoringOtherApps:true)
        $0.makeKeyAndOrderFront(nil)
    },_ completion:@escaping (Annotation?) -> Void) {
        self.completion = completion
        previous = NSWorkspace.shared.frontmostApplication
        NotificationCenter.default.addObserver(self,selector:#selector(cancelOperation(_:)),name:NSApplication.didChangeScreenParametersNotification,object:nil)
        present(panel!)
        panel?.makeFirstResponder(self)
    }

    override func resetCursorRects() { addCursorRect(bounds,cursor:.crosshair) }
    override func draw(_ rect:NSRect) {
        image.draw(in:bounds,from:.zero,operation:.copy,fraction:1,respectFlipped:true,hints:nil)
        guard !box.isEmpty else { return }
        let path = NSBezierPath(rect:box)
        NSColor.black.setStroke()
        path.lineWidth = 5
        path.stroke()
        NSColor.systemYellow.setStroke()
        path.lineWidth = 3
        path.stroke()
    }

    override func mouseDown(with event:NSEvent) {
        start = convert(event.locationInWindow,from:nil)
        window?.makeFirstResponder(self)
        field.isHidden = true
        hint.isHidden = true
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
            hint.isHidden = false
            box = .zero
            return
        }
        let width = min(310,bounds.width)
        let x = box.maxX+8+width <= bounds.width ? box.maxX+8 : max(0,min(box.minX,bounds.width-width))
        let y = x > box.maxX ? box.minY : box.maxY+40 <= bounds.height ? box.maxY+8 : box.minY-40
        field.frame = CGRect(x:x,y:max(0,min(y,bounds.height-32)),width:width,height:32)
        field.isHidden = false
        window?.makeFirstResponder(field)
    }

    override func cancelOperation(_ sender:Any?) { close(nil) }

    func control(_ control:NSControl,textView:NSTextView,doCommandBy command:Selector) -> Bool {
        switch command {
        case #selector(cancelOperation(_:)): close(nil)
        case #selector(insertNewline(_:)):
            guard !field.isHidden else { return false }
            let text = textView.string.trimmingCharacters(in:.whitespacesAndNewlines)
            guard text.utf8.count <= 4096 else {
                hint.stringValue = label("메모를 줄여 주세요 (4 KB)","Shorten the note (4 KB)")
                hint.isHidden = false
                return true
            }
            func unit(_ n:CGFloat,_ total:CGFloat) -> Int { Int((10000*n/total).rounded()) }
            let x = unit(box.minX,bounds.width), y = unit(box.minY,bounds.height)
            let w = unit(box.maxX,bounds.width)-x, h = unit(box.maxY,bounds.height)-y
            guard w > 0, h > 0 else { return false }
            close(Annotation(ms:ms,rect:[x,y,w,h],text:text))
        default: return false
        }
        return true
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

    static func snapshot(_ path:String) async throws {
        guard let screen = display, let id = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? UInt32 else { throw CaptureIssue.display }
        let target = try await Selection.resolve("--display",String(id))
        let options = SCStreamConfiguration()
        options.width = Int(target.size.width*screen.backingScaleFactor)
        options.height = Int(target.size.height*screen.backingScaleFactor)
        let image = try await SCScreenshotManager.captureImage(contentFilter:target.filter,configuration:options)
        let view = AnnotationView(image,on:screen,ms:0,status:label("화면 전체 저장","Saves entire display"))
        let note = await withCheckedContinuation { reply in view.show { reply.resume(returning:$0) } }
        guard let note else { throw Cancelled() }
        try writeFrame(image,path)
        note.emit()
    }
}
