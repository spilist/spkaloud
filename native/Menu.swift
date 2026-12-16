import AppKit
import Carbon.HIToolbox

struct Response: Decodable {
    let id: String?
    let microphone: Bool?
    let scope: String?
    let input: String?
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
    private var feedbackUntil = 0.0
    private var keys = [UInt32:EventHotKeyRef]()
    private var latest: String?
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
        InstallEventHandler(GetApplicationEventTarget(), { _, event, _ in
            var hot = EventHotKeyID()
            guard GetEventParameter(event,EventParamName(kEventParamDirectObject),EventParamType(typeEventHotKeyID),nil,MemoryLayout<EventHotKeyID>.size,nil,&hot) == noErr, hot.signature == 0x53504B41 else { return OSStatus(eventNotHandledErr) }
            let code = hot.id
            DispatchQueue.main.async {
                guard let app = NSApp.delegate as? Menu, app.keys[code] != nil else { return }
                if code == 1 { app.mark() } else if code == 2 { app.stop() }
            }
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
        releaseKeys()
        if response != nil {
            timer = Timer.scheduledTimer(withTimeInterval:NSWorkspace.shared.accessibilityDisplayShouldReduceMotion ? 1 : 0.125,repeats:true) { _ in
                MainActor.assumeIsolated { (NSApp.delegate as? Menu)?.tick() }
            }
            #if !FIXTURE
            if !NSWorkspace.shared.isVoiceOverEnabled {
                for (id,key) in [(UInt32(1),kVK_ANSI_M),(UInt32(2),kVK_ANSI_S)] {
                    var hotkey: EventHotKeyRef?
                    if RegisterEventHotKey(UInt32(key),UInt32(controlKey | optionKey),
                        EventHotKeyID(signature:0x53504B41,id:id),GetApplicationEventTarget(),OptionBits(kEventHotKeyExclusive),&hotkey) == noErr {
                        keys[id] = hotkey
                    }
                }
            }
            #endif
        }
        render()
    }

    private func releaseKeys() {
        for key in keys.values { UnregisterEventHotKey(key) }
        keys.removeAll()
    }

    private func tick() {
        guard let button = item.button else { return }
        let now = ProcessInfo.processInfo.systemUptime
        let t = max(0,Int(now - began))
        let title = active == nil ? "" : now < feedbackUntil ? " ✓" : String(format:" %02d:%02d",t/60,t%60)
        if button.title != title { button.title = title }
        let index = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion ? 0 : Int(now * 8) % Mark.recording.count
        button.image = active == nil ? Mark.idle : Mark.recording[index]
    }

    private func render() {
        menu.removeAllItems()
        func add(_ title:String,_ action:Selector? = nil) -> NSMenuItem {
            let entry = menu.addItem(withTitle:title,action:action,keyEquivalent:"")
            entry.target = self
            return entry
        }
        item.button?.contentTintColor = active == nil ? nil : .systemRed
        item.button?.imagePosition = .imageLeading
        tick()
        if busy {
            _ = add(active == nil ? label("녹화 준비 중…","Preparing…") : label("저장 중…","Saving…"))
        } else if let active {
            let names = ["app":label("앱","Application"),"window":label("윈도우","Window"),"display":label("전체 화면","Display"),"region":label("선택 영역","Selection")]
            let name = names[active.scope ?? ""] ?? "spkaloud"
            let mic = active.microphone == true ? label("마이크 켜짐","Mic On") : label("마이크 꺼짐","Mic Off")
            menu.addItem(.sectionHeader(title:name+" · "+mic))
            let input = ["commands":label("포인터와 편집 동작 기록 중","Recording Pointer & Actions"),"pointer":label("포인터만 기록 중","Pointer Only")]
            _ = add(input[active.input ?? ""] ?? label("조작 기록 꺼짐","Actions Off"))
            menu.addItem(.separator())
            let mark = add(label("북마크 추가","Add Bookmark"),#selector(mark))
            let stop = add(label("녹화 중지","Stop Recording"),#selector(stop))
            for (id,entry,key) in [(UInt32(1),mark,"m"),(UInt32(2),stop,"s")] where keys[id] != nil {
                entry.keyEquivalent = key
                entry.keyEquivalentModifierMask = [.control,.option]
            }
            if let notice { _ = add(notice) }
        } else {
            menu.addItem(.sectionHeader(title:label("녹화 대상","Record")))
            for (name,scope) in [(label("앱…","Application…"),"app"),(label("윈도우…","Window…"),"window"),(label("전체 화면…","Entire Screen…"),"display"),(label("선택 영역…","Selected Portion…"),"region")] {
                add(name,#selector(start(_:))).representedObject = scope
            }
            menu.addItem(.separator())
            add(label("마이크","Microphone"),#selector(toggle)).state = mic ? .on : .off
            _ = add(label("조작 기록 설정…","Interaction Settings…"),#selector(review))
        }
        menu.addItem(.separator())
        if latest != nil && active == nil { _ = add(label("최근 녹화 열기","Open Last Recording"),#selector(openLast)) }
        _ = add(label("녹화 폴더 열기","Show Recordings"),#selector(folder))
        if !owned && !busy { _ = add(label("spkaloud 종료","Quit spkaloud"),#selector(quit)) }
    }

    @objc private func openLast() {
        guard let latest else { return }
        NSWorkspace.shared.open(home.appendingPathComponent(latest).appendingPathComponent("recording.mov"))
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
                if result?.durationMs != nil { latest = result?.id }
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
                    notice = String(format:label("최근 북마크 %02d:%02d","Last Bookmark %02d:%02d"),ms/60000,ms/1000%60)
                    render()
                    feedbackUntil = ProcessInfo.processInfo.systemUptime + 0.9
                    tick()
                }
            } catch { alert(error.localizedDescription) }
        }
    }

    @objc private func stop() {
        guard let id = active?.id, !busy else { return }
        releaseKeys()
        busy = true
        render()
        Task {
            do { latest = try await run(["stop",id])?.id }
            catch { if active?.id == id { alert(error.localizedDescription) } }
            if active?.id == id {
                busy = false
                if !owned { refresh() }
                render()
            }
        }
    }

    @objc private func review() {
        Task {
            do { _ = try await run(["actions"]) }
            catch { alert(error.localizedDescription) }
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
