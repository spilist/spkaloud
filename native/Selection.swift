import AppKit
import ScreenCaptureKit

struct Selection {
    let filter: SCContentFilter
    var region: CGRect?
    var size: CGSize { region?.size ?? filter.contentRect.size }

    @MainActor static func resolve(_ kind: String, _ value: String) async throws -> Selection {
        if kind == "--pick" {
            let picker = Picker()
            let filter = try await picker.select(value)
            return Selection(filter: filter)
        }
        let content = try await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: true)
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
            let rect = try await Region.choose(value, display)
            return Selection(filter: SCContentFilter(display: display, excludingWindows: []), region: rect)
        case "--display":
            return Selection(filter: SCContentFilter(display: display, excludingWindows: []))
        default: throw Failure("Unknown capture scope")
        }
    }
}

final class Picker: NSObject, SCContentSharingPickerObserver {
    private var answer: CheckedContinuation<SCContentFilter, Error>?

    @MainActor func select(_ kind: String) async throws -> SCContentFilter {
        var config = SCContentSharingPickerConfiguration()
        switch kind {
        case "app": config.allowedPickerModes = .singleApplication
        case "window": config.allowedPickerModes = .singleWindow
        case "display": config.allowedPickerModes = .singleDisplay
        default: throw Failure("Invalid selection")
        }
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

struct Cancelled: Error {}

final class RegionPanel: NSPanel { override var canBecomeKey: Bool { true } }

final class Region: NSView {
    private var answer: CheckedContinuation<CGRect, Error>?
    private var origin = CGPoint.zero
    private var box = CGRect.zero
    override var isFlipped: Bool { true }
    override var acceptsFirstResponder: Bool { true }
    override func resetCursorRects() { addCursorRect(bounds, cursor: .crosshair) }
    override func draw(_ dirtyRect: NSRect) {
        NSColor.black.withAlphaComponent(0.35).setFill()
        bounds.fill()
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
        if box.width >= 16 && box.height >= 16 {
            answer?.resume(returning: box)
            answer = nil
        } else { cancelOperation(nil) }
    }
    override func cancelOperation(_ sender: Any?) {
        answer?.resume(throwing: Cancelled())
        answer = nil
    }

    static func choose(_ value:String, _ display:SCDisplay) async throws -> CGRect {
        let bounds = CGRect(x:0,y:0,width:display.width,height:display.height)
        if value != "pick" {
            let parts = value.split(separator:",",omittingEmptySubsequences:false).map { Int($0) }
            let n = parts.compactMap { $0 }
            try check(parts.count == 4 && n.count == 4 && n[2] >= 16 && n[3] >= 16,"Expected x,y,width,height")
            let rect = CGRect(x:n[0],y:n[1],width:n[2],height:n[3])
            try check(bounds.contains(rect),"Region outside main display")
            return rect
        }
        guard let screen = NSScreen.screens.first, screen.frame.size == bounds.size else { throw Failure("Display changed") }
        let panel = RegionPanel(contentRect:screen.frame,styleMask:[.borderless],backing:.buffered,defer:false)
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.level = .screenSaver
        panel.collectionBehavior = [.canJoinAllSpaces,.fullScreenAuxiliary]
        let view = Region(frame:bounds)
        panel.contentView = view
        panel.makeFirstResponder(view)
        NSApp.activate(ignoringOtherApps:true)
        panel.makeKeyAndOrderFront(nil)
        defer { panel.orderOut(nil) }
        return try await withCheckedThrowingContinuation { view.answer = $0 }
    }
}
