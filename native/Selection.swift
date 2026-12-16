import AppKit
import ScreenCaptureKit

struct Area {
    let display: CGDirectDisplayID
    let frame: CGRect
    let rect: CGRect
    var needsAccess = false

    func validate() throws {
        guard CGDisplayIsOnline(display) != 0, CGDisplayBounds(display) == frame else { throw CaptureIssue.display }
    }
}

struct Selection {
    let filter: SCContentFilter
    private(set) var area: Area?
    var region: CGRect? { area?.rect }
    var size: CGSize { region?.size ?? filter.contentRect.size }

    static func cropped(_ area:Area, in content:SCShareableContent) throws -> Selection {
        try area.validate()
        guard let display = content.displays.first(where:{ $0.displayID == area.display }),
              display.frame == area.frame else { throw CaptureIssue.display }
        return Selection(filter:SCContentFilter(display:display,excludingWindows:[]),area:area)
    }

    @MainActor static func resolve(_ kind:String, _ value:String) async throws -> Selection {
        func lookup() async throws -> SCShareableContent {
            try await SCShareableContent.excludingDesktopWindows(false,onScreenWindowsOnly:true)
        }
        if kind == "--pick" {
            guard let target = Target(rawValue:value) else { throw Failure("Invalid selection") }
            return try await target.resolve(pick:{ try await Picker().select($0) },
                                            drag:{
                var area = try await Region.choose()
                area.needsAccess = !CGPreflightScreenCaptureAccess()
                return area
            },lookup:lookup)
        }
        let content = try await lookup()
        if kind == "--window" {
            guard let id = UInt32(value), let window = content.windows.first(where: { $0.windowID == id }) else {
                throw Failure("Window unavailable")
            }
            return Selection(filter: SCContentFilter(desktopIndependentWindow: window))
        }
        let id = kind == "--display" && value != "main" ? UInt32(value) : CGMainDisplayID()
        guard let display = content.displays.first(where: { $0.displayID == id }) else {
            throw Failure("Display unavailable")
        }
        switch kind {
        case "--app":
            let apps = content.applications.filter { !$0.applicationName.isEmpty &&
                ($0.bundleIdentifier == value || $0.applicationName == value) }
            try check(apps.count == 1, "Choose one running app by exact name or bundle identifier")
            return Selection(filter: SCContentFilter(display: display, including: apps, exceptingWindows: []))
        case "--region":
            let rect = try Region.parse(value,width:display.width,height:display.height)
            return Selection(filter: SCContentFilter(display: display, excludingWindows: []), area: Area(display:display.displayID,frame:display.frame,rect:rect))
        case "--display":
            return Selection(filter: SCContentFilter(display: display, excludingWindows: []))
        default: throw Failure("Unknown capture scope")
        }
    }
}

final class Picker: NSObject, SCContentSharingPickerObserver {
    private var answer: CheckedContinuation<SCContentFilter, Error>?

    @MainActor func select(_ mode:SCContentSharingPickerMode) async throws -> SCContentFilter {
        var config = SCContentSharingPickerConfiguration()
        config.allowedPickerModes = mode
        config.allowsChangingSelectedContent = false
        let picker = SCContentSharingPicker.shared
        picker.defaultConfiguration = config
        picker.add(self)
        defer { picker.remove(self) }
        picker.isActive = true
        return try await withCheckedThrowingContinuation {
            answer = $0
            picker.present()
        }
    }

    private func reply(_ result: Result<SCContentFilter,Error>) {
        DispatchQueue.main.async {
            self.answer?.resume(with: result)
            self.answer = nil
        }
    }

    func contentSharingPicker(_ picker: SCContentSharingPicker, didCancelFor stream: SCStream?) {
        reply(.failure(Cancelled()))
    }

    func contentSharingPicker(_ picker: SCContentSharingPicker, didUpdateWith filter: SCContentFilter, for stream: SCStream?) {
        reply(.success(filter))
    }

    func contentSharingPickerStartDidFailWithError(_ error: Error) { reply(.failure(error)) }
}


final class RegionPanel: NSPanel { override var canBecomeKey: Bool { true } }

final class Region: NSView {
    private var answer: ((Result<CGRect, Error>) -> Void)?
    override func acceptsFirstMouse(for event:NSEvent?) -> Bool { true }
    override func rightMouseDown(with event:NSEvent) { cancelOperation(nil) }
    private var origin = CGPoint.zero
    private var box = CGRect.zero
    private var retry = false
    override var isFlipped: Bool { true }
    override var acceptsFirstResponder: Bool { true }
    override func resetCursorRects() { addCursorRect(bounds, cursor: .crosshair) }
    override func draw(_ dirtyRect: NSRect) {
        NSColor.black.withAlphaComponent(0.35).setFill()
        bounds.fill()
        if box.isEmpty {
            let hint = retry ? label("16 × 16 이상으로 다시 드래그하세요  ·  Esc 취소","Drag at least 16 × 16  ·  Esc to cancel")
                : label("녹화할 영역을 드래그하세요  ·  Esc 취소","Drag to select an area  ·  Esc to cancel")
            let text = NSAttributedString(string:hint,attributes:[.font:NSFont.systemFont(ofSize:15,weight:.medium),.foregroundColor:NSColor.white])
            let rect = CGRect(origin:CGPoint(x:bounds.midX-text.size().width/2,y:bounds.midY-text.size().height/2),size:text.size())
            NSColor.black.withAlphaComponent(0.8).setFill()
            NSBezierPath(roundedRect:rect.insetBy(dx:-14,dy:-9),xRadius:10,yRadius:10).fill()
            text.draw(in:rect)
            return
        }
        box.fill(using: .clear)
        NSColor.white.setStroke()
        NSBezierPath(rect: box).stroke()
    }
    override func mouseDown(with event: NSEvent) { origin = convert(event.locationInWindow, from: nil) }
    override func mouseDragged(with event: NSEvent) {
        let end = convert(event.locationInWindow, from: nil)
        box = CGRect(x:origin.x,y:origin.y,width:end.x-origin.x,height:end.y-origin.y).standardized.integral.intersection(bounds)
        needsDisplay = true
    }
    override func mouseUp(with event: NSEvent) {
        mouseDragged(with: event)
        guard let rect = Self.validated(box,in:bounds.size) else {
            box = .zero
            retry = true
            needsDisplay = true
            return
        }
        finish(.success(rect))
    }

    private func finish(_ result:Result<CGRect,Error>) {
        let pending = answer
        answer = nil
        pending?(result)
    }

    override func cancelOperation(_ sender: Any?) { finish(.failure(Cancelled())) }
    @objc private func changed(_ note:Notification) { finish(.failure(CaptureIssue.display)) }

    static func configure(_ options:SCStreamConfiguration,rect:CGRect?,size:CGSize) throws {
        guard let rect, let valid = validated(rect,in:size) else { throw CaptureIssue.display }
        options.sourceRect = valid
    }

    static func validated(_ rect:CGRect,in size:CGSize) -> CGRect? {
        guard let x = Int(exactly:rect.origin.x), let y = Int(exactly:rect.origin.y),
              let w = Int(exactly:rect.width), let h = Int(exactly:rect.height),
              let width = Int(exactly:size.width), let height = Int(exactly:size.height),
              fits(x,w,width), fits(y,h,height) else { return nil }
        return rect
    }

    static func parse(_ value:String,width:Int,height:Int) throws -> CGRect {
        let parts = value.split(separator:",",omittingEmptySubsequences:false)
        let n = parts.compactMap { Int($0) }
        guard parts.count == 4, n.count == 4,
              fits(n[0],n[2],width), fits(n[1],n[3],height) else {
            throw Failure("Expected x,y,width,height inside the display, at least 16×16")
        }
        return CGRect(x:n[0],y:n[1],width:n[2],height:n[3])
    }

    static func choose(present: @MainActor ([RegionPanel]) -> Void = { panels in
        NSApp.activate(ignoringOtherApps:true)
        for panel in panels { panel.orderFront(nil) }
        (panels.first { $0.frame.contains(NSEvent.mouseLocation) } ?? panels.first)?.makeKeyAndOrderFront(nil)
    }) async throws -> Area {
        let screens = NSScreen.screens
        guard !screens.isEmpty else { throw CaptureIssue.display }
        let center = NotificationCenter.default
        var panels = [RegionPanel]()
        var views = [Region]()
        var pending: CheckedContinuation<Area,Error>?
        defer {
            for view in views {
                center.removeObserver(view)
                view.answer = nil
            }
            for panel in panels { panel.orderOut(nil) }
        }
        for screen in screens {
            guard let id = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? UInt32 else { throw CaptureIssue.display }
            let frame = CGDisplayBounds(id)
            guard frame.size == screen.frame.size else { throw CaptureIssue.display }
            let panel = RegionPanel(contentRect:screen.frame,styleMask:[.borderless],backing:.buffered,defer:false)
            panel.isOpaque = false
            panel.backgroundColor = .clear
            panel.level = .screenSaver
            panel.collectionBehavior = [.canJoinAllSpaces,.fullScreenAuxiliary]
            let view = Region(frame:CGRect(origin:.zero,size:screen.frame.size))
            panel.contentView = view
            panel.makeFirstResponder(view)
            center.addObserver(view,selector:#selector(changed(_:)),name:NSApplication.didChangeScreenParametersNotification,object:nil)
            center.addObserver(view,selector:#selector(cancelOperation(_:)),name:NSApplication.didResignActiveNotification,object:nil)
            view.answer = { result in
                let reply = pending
                pending = nil
                reply?.resume(with:result.map { Area(display:id,frame:frame,rect:$0) })
            }
            views.append(view)
            panels.append(panel)
        }
        return try await withCheckedThrowingContinuation {
            pending = $0
            present(panels)
        }
    }
}
