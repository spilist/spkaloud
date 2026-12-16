import AppKit
import Carbon.HIToolbox
import ScreenCaptureKit

struct Surface {
    let pid: pid_t
    let id: CGWindowID
    let bounds: CGRect
}

struct ActivityScope {
    let display: CGRect?
    let app: pid_t?
    let window: CGWindowID?

    func area(_ target: Surface, front: pid_t) -> CGRect? {
        guard target.pid == front, front > 0, app == nil || app == front,
              window == nil || window == target.id else { return nil }
        if window != nil { return target.bounds }
        return display
    }

    func point(_ p: CGPoint, surfaces: [Surface], front: pid_t) -> (Int,Int)? {
        guard let target = surfaces.first(where: {$0.bounds.contains(p)}),
              let rect = area(target, front:front), rect.contains(p),
              rect.width > 0, rect.height > 0 else { return nil }
        return (Int((p.x-rect.minX)*10000/rect.width),Int((p.y-rect.minY)*10000/rect.height))
    }

    func permitsCommands(_ surfaces:[Surface], front:pid_t) -> Bool {
        guard let app, app == front else { return false }
        let owned = surfaces.filter { $0.pid == app }
        guard let first = owned.first, let rect = area(first,front:front) else { return false }
        if window != nil { return owned.count == 1 }
        return owned.allSatisfy { rect.contains($0.bounds) }
    }
}

#if !FIXTURE
@available(macOS 15.2,*)
extension Selection {
    func activityScope(_ kind:String) -> ActivityScope? {
        if kind == "window" {
            let windows = filter.includedWindows
            guard windows.count == 1, let app = windows[0].owningApplication else { return nil }
            return ActivityScope(display:nil,app:app.processID,window:windows[0].windowID)
        }
        let displays = filter.includedDisplays
        guard displays.count == 1 else { return nil }
        let frame = displays[0].frame
        let rect = region?.offsetBy(dx:frame.minX,dy:frame.minY) ?? frame
        if kind == "app" {
            let apps = filter.includedApplications
            guard apps.count == 1 else { return nil }
            return ActivityScope(display:rect,app:apps[0].processID,window:nil)
        }
        guard kind == "region" || kind == "display" else { return nil }
        return ActivityScope(display:rect,app:nil,window:nil)
    }
}

@MainActor final class Activity {
    private let scope: ActivityScope
    private var pointer: Any?
    private var commands: CFMachPort?
    private var lastMove = -1.0
    private var wheel: (x:Int, y:Int, dx:CGFloat, dy:CGFloat)?
    private var typed = false
    private var interval: Timer?
    private var scrollTimer: Timer?
    private var enabled = false

    init(_ scope: ActivityScope) { self.scope = scope }

    static func permission(review:Bool = false) -> Bool {
        let settings = UserDefaults.standard
        let key = "feedbackActions"
        if review || settings.object(forKey:key) == nil {
            let alert = NSAlert()
            alert.messageText = label("피드백에 조작 기록 포함", "Include interactions in feedback")
            alert.informativeText = label("녹화 중 선택한 범위의 포인터 동작을 기록합니다. 앱이나 창을 선택하면 일부 편집 명령과 타이핑 여부도 남깁니다. 입력한 글자나 클립보드 내용은 이벤트에 남기지 않습니다. 이 선택은 다음 녹화에도 적용됩니다.", "Record pointer actions in the selected area. For an app or window, also record common editing commands and whether typing occurred. No typed text or clipboard contents are saved. This choice applies to future recordings.")
            alert.addButton(withTitle:label("조작 기록 포함","Include Actions"))
            alert.addButton(withTitle:label("포함하지 않기","Skip Actions")).keyEquivalent = "\u{1b}"
            NSApp.activate(ignoringOtherApps:true)
            settings.set(alert.runModal() == .alertFirstButtonReturn,forKey:key)
        }
        guard settings.bool(forKey:key) else { return false }
        return CGPreflightListenEventAccess() || CGRequestListenEventAccess()
    }

    private var front: pid_t { NSWorkspace.shared.frontmostApplication?.processIdentifier ?? -1 }

    private func surfaces() -> [Surface] {
        guard let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly,.excludeDesktopElements],kCGNullWindowID) as? [[String:Any]] else { return [] }
        var result = [Surface]()
        for entry in list {
            guard let pid = entry[kCGWindowOwnerPID as String] as? pid_t,
                  let id = entry[kCGWindowNumber as String] as? CGWindowID,
                  let bounds = entry[kCGWindowBounds as String] as? NSDictionary,
                  let rect = CGRect(dictionaryRepresentation:bounds) else { return [] }
            result.append(Surface(pid:pid,id:id,bounds:rect))
        }
        return result
    }

    func start() -> String {
        enabled = true
        pointer = NSEvent.addGlobalMonitorForEvents(matching:[.leftMouseDown,.rightMouseDown,.leftMouseUp,.rightMouseUp,.mouseMoved,.leftMouseDragged,.rightMouseDragged,.scrollWheel]) { [weak self] event in
            self?.pointerEvent(event)
        }
        guard pointer != nil else { return "off" }
        scrollTimer = Timer.scheduledTimer(withTimeInterval:0.1,repeats:true) { [weak self] _ in
            MainActor.assumeIsolated { self?.flushScroll() }
        }
        guard let pid = scope.app, pid > 0 else { return "pointer" }
        let mask = CGEventMask(1) << CGEventType.keyDown.rawValue
        guard let port = CGEvent.tapCreateForPid(pid:pid,place:.tailAppendEventTap,options:.listenOnly,eventsOfInterest:mask,callback:{ _,type,event,context in
            if type == .keyDown, let context {
                MainActor.assumeIsolated {
                    Unmanaged<Activity>.fromOpaque(context).takeUnretainedValue().command(event)
                }
            }
            return Unmanaged.passUnretained(event)
        },userInfo:Unmanaged.passUnretained(self).toOpaque()) else { return "pointer" }
        commands = port
        CFRunLoopAddSource(CFRunLoopGetMain(),CFMachPortCreateRunLoopSource(nil,port,0),.commonModes)
        interval = Timer.scheduledTimer(withTimeInterval:1,repeats:true) { [weak self] _ in
            MainActor.assumeIsolated { self?.flushTyping() }
        }
        return "commands"
    }

    func stop() {
        enabled = false
        if let pointer { NSEvent.removeMonitor(pointer); self.pointer = nil }
        if let commands { CFMachPortInvalidate(commands); self.commands = nil }
        interval?.invalidate()
        scrollTimer?.invalidate()
        flushTyping()
        flushScroll()
    }

    private func flushTyping() {
        if typed { emit("typing"); typed = false }
    }

    private func emit(_ action:String) {
        print(action)
        fflush(stdout)
    }

    private func flushScroll() {
        guard let value = wheel else { return }
        wheel = nil
        emit("scroll \(value.x) \(value.y) \(Int(value.dx.rounded())) \(Int(value.dy.rounded()))")
    }

    private func pointerEvent(_ event:NSEvent) {
        guard enabled, let input = event.cgEvent, !IsSecureEventInputEnabled() else { return }
        let kind:String
        switch event.type {
        case .leftMouseDown: kind = event.clickCount == 2 ? "doubleClick" : "click"
        case .rightMouseDown: kind = "rightClick"
        case .leftMouseUp,.rightMouseUp: kind = "release"
        case .scrollWheel: kind = "scroll"
        default:
            guard event.timestamp - lastMove >= 0.08 else { return }
            lastMove = event.timestamp
            kind = event.type == .mouseMoved ? "move" : "drag"
        }
        guard let (x,y) = scope.point(input.location,surfaces:surfaces(),front:front) else { return }
        if kind == "scroll" {
            let dx = event.scrollingDeltaX
            let dy = event.scrollingDeltaY
            guard dx.isFinite, dy.isFinite, abs(dx)<100000, abs(dy)<100000 else { return }
            if let previous = wheel, previous.dx*dx >= 0, previous.dy*dy >= 0 {
                wheel = (x,y,previous.dx+dx,previous.dy+dy)
            } else {
                flushScroll()
                wheel = (x,y,dx,dy)
            }
        } else {
            flushScroll()
            emit("\(kind) \(x) \(y)")
        }
    }

    private func command(_ event: CGEvent) {
        guard enabled, !IsSecureEventInputEnabled(), front == scope.app,
              scope.permitsCommands(surfaces(),front:front) else { return }
        let flags = event.flags.intersection([.maskCommand,.maskShift,.maskControl,.maskAlternate])
        let action: String
        if flags == .maskCommand || flags == [.maskCommand,.maskShift] {
            switch event.getIntegerValueField(.keyboardEventKeycode) {
            case 6: action = flags.contains(.maskShift) ? "redo" : "undo"
            case 1 where flags == .maskCommand: action = "save"
            case 3 where flags == .maskCommand: action = "find"
            case 0 where flags == .maskCommand: action = "selectAll"
            case 7 where flags == .maskCommand: action = "cut"
            case 8 where flags == .maskCommand: action = "copy"
            case 9 where flags == .maskCommand: action = "paste"
            default: return
            }
        } else if flags.isEmpty || flags == .maskShift {
            switch event.getIntegerValueField(.keyboardEventKeycode) {
            case 123: action = "left"
            case 124: action = "right"
            case 125: action = "down"
            case 126: action = "up"
            case 53: action = "escape"
            case 36,76: action = "enter"
            case 51,117: action = "delete"
            case 48: action = "tab"
            default: typed = true; return
            }
        } else { return }
        emit("command " + action)
    }
}
#endif
