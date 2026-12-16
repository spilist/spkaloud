import AppKit
import Carbon.HIToolbox

struct Response: Decodable {
    let id: String?
    let microphone: Bool?
    let scope: String?
    let elapsedMs: Int?
    let durationMs: Int?
    let ms: Int?
}

#if !FIXTURE
@main
#endif
@MainActor final class Menu: NSObject, NSApplicationDelegate {
    let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    private let menu = NSMenu()
    private let cli = Bundle.main.executableURL!.deletingLastPathComponent().appendingPathComponent("spka")
    private let home = ProcessInfo.processInfo.environment["SPKA_HOME"].map { URL(fileURLWithPath:$0) }
        ?? FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Movies/spkaloud")
    private var active: Response?
    private var began = 0.0
    private var mic = true
    private var busy = false
    private var owned = false
    private var timer: Timer?
    private var hotkey: EventHotKeyRef?
    private var watch: DispatchSourceFileSystemObject?
    private var notice: String?
    private var revision = 0

    static func main() {
        let app = NSApplication.shared
        let delegate = Menu()
        app.delegate = delegate
        withExtendedLifetime(delegate) { app.run() }
    }

    func applicationDidFinishLaunching(_ note: Notification) {
        item.menu = menu
        var key = EventTypeSpec(eventClass: OSType(kEventClassKeyboard),eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(), { _, _, _ in
            DispatchQueue.main.async { (NSApp.delegate as? Menu)?.mark() }
            return noErr
        },1,&key,nil,nil)
        do {
            try FileManager.default.createDirectory(at:home,withIntermediateDirectories:true,attributes:[.posixPermissions:0o700])
            let fd = open(home.path,O_EVTONLY)
            guard fd >= 0 else { throw CocoaError(.fileReadNoPermission) }
            let source = DispatchSource.makeFileSystemObjectSource(fileDescriptor:fd,eventMask:.write,queue:.main)
            source.setEventHandler { [weak self] in self?.refresh() }
            source.setCancelHandler { close(fd) }
            watch = source
            source.resume()
        } catch { alert(error.localizedDescription) }
        render()
        refresh()
    }

    private func refresh() {
        guard !owned && !busy else { return }
        revision += 1
        let expected = revision
        Task {
            let response = try? await run(["status"])
            if expected == revision && !owned && !busy { update(response) }
        }
    }

    private func run(_ args:[String]) async throws -> Response? {
        let process = Process()
        process.executableURL = cli
        process.arguments = args
        let output = Pipe()
        let errors = Pipe()
        process.standardOutput = output
        process.standardError = errors
        try process.run()
        async let diagnostics: Data = withCheckedContinuation { reply in
            DispatchQueue.global().async {
                reply.resume(returning:errors.fileHandleForReading.readDataToEndOfFile())
            }
        }
        let result:Response? = await withCheckedContinuation { reply in
            DispatchQueue.global().async {
                var pending = Data()
                var last: Response?
                while true {
                    let chunk = output.fileHandleForReading.availableData
                    if chunk.isEmpty { break }
                    pending.append(chunk)
                    while let end = pending.firstIndex(of:10) {
                        let line = pending[..<end]
                        pending.removeSubrange(...end)
                        last = try? JSONDecoder().decode(Response.self,from:line)
                        if args.first == "start", let state = last, state.scope != nil {
                            DispatchQueue.main.async {
                                self.busy = false
                                self.update(state)
                            }
                        }
                    }
                }
                process.waitUntilExit()
                reply.resume(returning:last)
            }
        }
        let message = await diagnostics
        guard process.terminationStatus == 0, let result else {
            throw Failure(String(decoding:message,as:UTF8.self))
        }
        return result
    }

    private func update(_ response: Response?) {
        if response?.id != nil && response?.id != active?.id { notice = nil }
        active = response
        began = ProcessInfo.processInfo.systemUptime - Double(response?.elapsedMs ?? 0)/1000
        timer?.invalidate()
        if let hotkey { UnregisterEventHotKey(hotkey); self.hotkey = nil }
        if response != nil {
            timer = Timer.scheduledTimer(withTimeInterval:1,repeats:true) { _ in
                MainActor.assumeIsolated { (NSApp.delegate as? Menu)?.tick() }
            }
            RegisterEventHotKey(UInt32(kVK_ANSI_M),UInt32(controlKey | optionKey),
                EventHotKeyID(signature:0x53504B41,id:1),GetApplicationEventTarget(),0,&hotkey)
        }
        render()
    }

    private func tick() {
        let t = max(0,Int(ProcessInfo.processInfo.systemUptime - began))
        item.button?.title = active == nil ? "" : String(format:" %02d:%02d",t/60,t%60)
    }

    private func render() {
        menu.removeAllItems()
        func add(_ title:String,_ action:Selector? = nil) -> NSMenuItem {
            let entry = menu.addItem(withTitle:title,action:action,keyEquivalent:"")
            entry.target = self
            return entry
        }
        let symbol = active != nil ? "record.circle.fill" : (busy ? "hourglass" : "record.circle")
        item.button?.image = NSImage(systemSymbolName:symbol,accessibilityDescription:"spkaloud")
        item.button?.contentTintColor = active == nil ? nil : .systemRed
        item.button?.imagePosition = .imageLeading
        tick()
        if busy {
            _ = add(active == nil ? "녹화 준비 중…" : "저장 중…")
        } else if let active {
            let name = ["app":"앱","window":"창","display":"화면","region":"영역"][active.scope ?? ""] ?? "녹화"
            _ = add(name + (active.microphone == true ? " · 마이크 켜짐" : " · 마이크 꺼짐"))
            _ = add(hotkey == nil ? "순간 표시" : "순간 표시    ⌃⌥M",#selector(mark))
            _ = add("녹화 중지",#selector(stop))
        } else {
            add("마이크",#selector(toggle)).state = mic ? .on : .off
            menu.addItem(.separator())
            for (label,scope) in [("앱 전체…","app"),("창 하나…","window"),("화면 전체…","display"),("영역 지정 · 주 화면…","region")] {
                add(label,#selector(start(_:))).representedObject = scope
            }
        }
        if let notice { _ = add(notice) }
        menu.addItem(.separator())
        _ = add("녹화 폴더 열기",#selector(folder))
        if !owned && !busy { _ = add("spkaloud 종료",#selector(quit)) }
    }

    @objc private func start(_ sender:NSMenuItem) {
        guard !owned, !busy, active == nil, let scope = sender.representedObject as? String else { return }
        let selection = scope == "region" ? ["--region","pick"] : ["--pick",scope]
        let args = ["start"] + selection + (mic ? [] : ["--screen-only"])
        owned = true
        busy = true
        notice = nil
        render()
        Task {
            do {
                let result = try await run(args)
                if result?.durationMs != nil { notice = "저장 완료" }
            } catch { alert(error.localizedDescription) }
            busy = false
            owned = false
            update(nil)
            refresh()
        }
    }

    @objc private func mark() {
        guard let id = active?.id, !busy else { return }
        Task {
            do {
                if let ms = try await run(["mark",id,""])?.ms, active?.id == id {
                    notice = String(format:"마지막 표시 %02d:%02d",ms/60000,ms/1000%60)
                    render()
                    item.button?.title = " ✓"
                }
            } catch { alert(error.localizedDescription) }
        }
    }

    @objc private func stop() {
        guard let id = active?.id, !busy else { return }
        busy = true
        render()
        Task {
            do { _ = try await run(["stop",id]) }
            catch { if active?.id == id { alert(error.localizedDescription) } }
            if active?.id == id {
                busy = false
                if !owned { refresh() }
                render()
            }
        }
    }

    @objc private func toggle() { mic.toggle(); render() }
    @objc private func folder() { NSWorkspace.shared.open(home) }
    @objc private func quit() { NSApp.terminate(nil) }

    private func alert(_ message:String) {
        let alert = NSAlert()
        alert.messageText = "spkaloud"
        alert.informativeText = message
        NSApp.activate(ignoringOtherApps:true)
        alert.runModal()
    }
}
