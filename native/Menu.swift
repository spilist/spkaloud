import AppKit
import AVFoundation
import Carbon.HIToolbox

struct Response: Decodable {
    let configured: Bool?
    let enabled: Bool?
    let granted: Bool?
    let supported: Bool?
    let latest: String?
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
@MainActor final class Menu: NSObject, NSApplicationDelegate, NSMenuDelegate {
    let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    private let menu = NSMenu()
    private let cli = Bundle.main.executableURL!.deletingLastPathComponent().appendingPathComponent("spka")
    private let home = ProcessInfo.processInfo.environment["SPKA_HOME"].map { URL(fileURLWithPath:$0) }
        ?? FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Movies/spkaloud")
    private var active: Response?
    private var began = 0.0
    #if FIXTURE
    private let preferences = UserDefaults(suiteName:"com.spilist.spkaloud.test." + URL(fileURLWithPath:ProcessInfo.processInfo.environment["SPKA_HOME"]!).lastPathComponent)!
    #else
    private let preferences = UserDefaults.standard
    #endif
    private var mic: Bool {
        get { preferences.object(forKey:"microphone") as? Bool ?? true }
        set { preferences.set(newValue,forKey:"microphone") }
    }
    private var actions: Response?
    private var setting = false
    private var preferenceRevision = 0
    private var actionEntry: NSMenuItem?
    private var micEntry: NSMenuItem?
    private var micBlocked: Bool {
        #if FIXTURE
        mic && ProcessInfo.processInfo.environment["MIC_DENIED"] != nil
        #else
        mic && [.denied,.restricted].contains(AVCaptureDevice.authorizationStatus(for:.audio))
        #endif
    }
    private var lastEntry: NSMenuItem?
    private var busy = false
    private var owned = false
    private var timer: Timer?
    private var feedbackUntil = 0.0
    private var keys = [UInt32:EventHotKeyRef]()
    private var latest: String?
    private var watch: DispatchSourceFileSystemObject?
    private var problem: CaptureIssue?
    private var notice: String?
    private var revision = 0

    static func main() {
        let app = NSApplication.shared
        let delegate = Menu()
        app.delegate = delegate
        withExtendedLifetime(delegate) { app.run() }
    }

    func applicationDidFinishLaunching(_ note: Notification) {
        item.button?.font = .monospacedDigitSystemFont(ofSize:NSFont.systemFontSize,weight:.regular)
        item.menu = menu
        menu.delegate = self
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
        readSettings()
    }

    func menuWillOpen(_ menu:NSMenu) {
        if !owned && !busy && active == nil {
            readSettings()
            refreshLast()
        }
    }

    private func readSettings(_ change:String? = nil) {
        guard !setting else { return }
        preferenceRevision += 1
        let expected = preferenceRevision
        setting = change != nil
        applySettings()
        Task {
            do {
                let value = try await run(change.map { ["actions",$0] } ?? ["actions"])
                guard expected == preferenceRevision else { return }
                actions = value
            } catch {
                guard expected == preferenceRevision else { return }
                if setting { alert(error.localizedDescription) }
                actions = nil
            }
            setting = false
            applySettings()
        }
    }

    private func applySettings() {
        let unavailable = micBlocked
        micEntry?.state = unavailable ? .mixed : (mic ? .on : .off)
        micEntry?.subtitle = unavailable ? label("마이크 접근 불가","Microphone unavailable") : nil
        let enabled = actions?.enabled == true
        let blocked = enabled && actions?.granted != true
        actionEntry?.title = label("조작 기록","Interactions") + (actions?.configured == false ? "…" : "")
        actionEntry?.state = blocked ? .mixed : (enabled ? .on : .off)
        actionEntry?.isEnabled = actions?.supported == true && !setting
        actionEntry?.subtitle = blocked ? label("입력 모니터링 접근 불가","Input Monitoring unavailable") : nil
        if let entry = actionEntry {
            if blocked && entry.submenu == nil {
                let warning = NSImage(systemSymbolName:"exclamationmark.triangle.fill",accessibilityDescription:entry.subtitle)
                entry.mixedStateImage = warning?.withSymbolConfiguration(.init(paletteColors:[.systemOrange]))
                let options = NSMenu()
                for (title,selector) in [
                    (label("시스템 설정 열기…","Open System Settings…"),#selector(inputSettings)),
                    (label("Finder에서 이 앱 보기","Show This App in Finder"),#selector(revealApp)),
                    (label("조작 기록 끄기","Turn Off Interactions"),#selector(review))
                ] {
                    if selector == #selector(review) { options.addItem(.separator()) }
                    options.addItem(withTitle:title,action:selector,keyEquivalent:"").target = self
                }
                entry.submenu = options
            } else if !blocked && entry.submenu != nil {
                entry.submenu = nil
                entry.target = self
                entry.action = #selector(review)
            }
        }
        actionEntry?.isHidden = actions?.supported == false
        for item in menu.items where item.action == #selector(start(_:)) {
            item.isEnabled = !setting
        }
    }

    private func refresh() {
        guard !owned && !busy else { return }
        revision += 1
        let expected = revision
        Task {
            let response = try? await run(["status"])
            guard expected == revision && !owned && !busy else { return }
            update(response)
            if response == nil { refreshLast() }
        }
    }

    private func refreshLast() {
        let expected = revision
        Task {
            let entry = try? await run(["latest"])
            guard expected == revision && !owned && !busy && active == nil else { return }
            latest = entry?.latest
            describeLast()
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
            if let issue = CaptureIssue(rawValue:process.terminationStatus) { throw issue }
            throw Failure(String(decoding:message,as:UTF8.self))
        }
        return result
    }

    private func update(_ response: Response?) {
        if response?.id != active?.id { notice = nil; feedbackUntil = 0 }
        active = response
        began = ProcessInfo.processInfo.systemUptime - Double(response?.elapsedMs ?? 0)/1000
        timer?.invalidate()
        releaseKeys()
        if response != nil {
            let ticker = Timer(timeInterval:NSWorkspace.shared.accessibilityDisplayShouldReduceMotion ? 1 : 0.125,repeats:true) { _ in
                MainActor.assumeIsolated { (NSApp.delegate as? Menu)?.tick() }
            }
            RunLoop.main.add(ticker,forMode:.common)
            timer = ticker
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
        let title = active == nil ? "" : String(format:" %02d:%02d",t/60,t%60)
        if button.title != title { button.title = title }
        let index = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion ? 0 : Int(now * 8) % Mark.recording.count
        button.image = active == nil ? (problem == nil ? Mark.idle : NSImage(systemSymbolName:"exclamationmark.triangle",accessibilityDescription:problem?.localizedDescription)) : now < feedbackUntil ? Mark.confirmed : Mark.recording[index]
    }

    private func render() {
        menu.removeAllItems()
        micEntry = nil
        actionEntry = nil
        lastEntry = nil
        menu.autoenablesItems = false
        func add(_ title:String,_ action:Selector? = nil) -> NSMenuItem {
            let entry = menu.addItem(withTitle:title,action:action,keyEquivalent:"")
            entry.target = self
            entry.isEnabled = action != nil
            return entry
        }
        item.button?.contentTintColor = active == nil ? nil : .systemRed
        item.button?.imagePosition = .imageLeading
        tick()
        if busy {
            _ = add(active == nil ? label("녹화 준비 중…","Preparing…") : label("저장 중…","Saving…"))
        } else if let active {
            let name = active.scope.flatMap(Target.init(rawValue:))?.name ?? "spkaloud"
            let mic = active.microphone == true ? label("마이크 켜짐","Mic On") : label("마이크 꺼짐","Mic Off")
            let inputs = ["commands":label("조작 기록","Interactions"),"pointer":label("포인터만","Pointer Only")]
            let input = inputs[active.input ?? ""] ?? label("조작 기록 꺼짐","Interactions Off")
            let summary = [name,mic,input].joined(separator:" · ")
            menu.addItem(.sectionHeader(title:summary))
            item.button?.toolTip = summary
            let mark = add(label("북마크 추가","Add Bookmark"),#selector(mark))
            let stop = add(label("녹화 중지","Stop Recording"),#selector(stop))
            for (id,entry,key) in [(UInt32(1),mark,"m"),(UInt32(2),stop,"s")] where keys[id] != nil {
                entry.keyEquivalent = key
                entry.keyEquivalentModifierMask = [.control,.option]
            }
            if let notice {
                menu.addItem(.separator())
                _ = add(notice)
            }
        } else {
            item.button?.toolTip = problem?.localizedDescription ?? "spkaloud"
            if let problem {
                menu.addItem(.sectionHeader(title:problem.localizedDescription))
                if problem == .screen || problem == .microphone {
                    let title = problem == .screen ? label("화면 기록 설정…","Screen Recording Settings…") : label("마이크 설정…","Microphone Settings…")
                    _ = add(title,#selector(permissionSettings))
                }
                menu.addItem(.separator())
            }
            menu.addItem(.sectionHeader(title:label("녹화 대상","Record")))
            for target in Target.allCases {
                add(target.title,#selector(start(_:))).representedObject = target.rawValue
            }
            menu.addItem(.separator())
            micEntry = add(label("마이크","Microphone"),#selector(toggle))
            actionEntry = add(label("조작 기록","Interactions"),#selector(review))
            applySettings()
        }
        menu.addItem(.separator())
        if active == nil && !busy {
            lastEntry = add(label("최근 녹화 열기","Open Last Recording"),#selector(openLast))
            describeLast()
        }
        _ = add(label("녹화 폴더 열기","Show Recordings"),#selector(folder))
        if !owned && !busy { _ = add(label("spkaloud 종료","Quit spkaloud"),#selector(quit)) }
    }

    private func describeLast() {
        lastEntry?.isHidden = latest == nil
        lastEntry?.toolTip = nil
        guard let latest else { return }
        let id = DateFormatter()
        id.locale = Locale(identifier:"en_US_POSIX")
        id.dateFormat = "yyyy-MM-dd-HH-mm-ss-SSS"
        if let date = Double(latest).map({ Date(timeIntervalSince1970:$0/1000) }) ?? id.date(from:latest) {
            let formatter = DateFormatter()
            formatter.doesRelativeDateFormatting = true
            formatter.dateStyle = .short
            formatter.timeStyle = .short
            lastEntry?.toolTip = formatter.string(from:date)
        }
    }

    @objc private func openLast() {
        guard let latest else { return }
        let movie = home.appendingPathComponent(latest).appendingPathComponent("recording.mov")
        guard FileManager.default.fileExists(atPath:movie.path), NSWorkspace.shared.open(movie) else {
            refresh()
            alert(label("녹화 파일을 열 수 없습니다. 녹화 폴더를 확인하세요.","Couldn’t open this recording. Check the recordings folder."))
            return
        }
    }

    @objc private func start(_ sender:NSMenuItem) {
        guard !owned, !busy, !setting, active == nil, let scope = sender.representedObject as? String else { return }
        let selection = ["--pick",scope]
        if micBlocked {
            let dialog = appAlert(CaptureIssue.microphone.localizedDescription,label("이번 녹화만 마이크 없이 시작할 수 있습니다.","Record without a microphone for this session only."))
            dialog.addButton(withTitle:label("마이크 없이 녹화","Record Without Mic"))
            dialog.addButton(withTitle:label("시스템 설정…","System Settings…"))
            dialog.addButton(withTitle:label("취소","Cancel")).keyEquivalent = "\u{1b}"
            switch dialog.runModal() {
            case .alertFirstButtonReturn: begin(selection,false)
            case .alertSecondButtonReturn: openPrivacy("Microphone")
            default: break
            }
            return
        }
        begin(selection,mic)
    }

    private func begin(_ selection:[String], _ mic:Bool) {
        let args = ["start"] + selection + (mic ? [] : ["--screen-only"])
        problem = nil
        owned = true
        busy = true
        notice = nil
        render()
        Task {
            do {
                let result = try await run(args)
                if result?.durationMs != nil { latest = result?.id }
            } catch {
                problem = (error as? CaptureIssue) ?? (active == nil ? .failed : .interrupted)
            }
            busy = false
            owned = false
            update(nil)
            refresh()
            readSettings()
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
            do {
                latest = try await run(["stop",id])?.id
                if !owned && active?.id == id {
                    busy = false
                    update(nil)
                    refresh()
                }
            } catch {
                guard active?.id == id else { return }
                busy = false
                if owned { update(active) } else { refresh() }
                alert(error.localizedDescription)
            }
        }
    }

    private func openPrivacy(_ section:String) {
        if let url = URL(string:"x-apple.systempreferences:com.apple.preference.security?Privacy_"+section) {
            NSWorkspace.shared.open(url)
        }
    }

    @objc private func revealApp() {
        NSWorkspace.shared.activateFileViewerSelecting([Bundle.main.bundleURL])
    }

    @objc private func permissionSettings() {
        openPrivacy(problem == .microphone ? "Microphone" : "ScreenCapture")
    }

    @objc private func inputSettings() { openPrivacy("ListenEvent") }

    @objc private func review() {
        guard let actions else { return }
        readSettings(actions.enabled == true ? "off" : "on")
    }

    @objc private func toggle() {
        mic.toggle()
        if !mic && problem == .microphone { problem = nil }
        render()
    }
    @objc private func folder() { NSWorkspace.shared.open(home) }
    @objc private func quit() { NSApp.terminate(nil) }

    private func alert(_ message:String) {
        let lines = message.split(separator:"\n").filter { !$0.hasPrefix("Recording (") }
        let detail = lines.first.map(String.init) ?? label("녹화를 완료하지 못했습니다. 녹화 폴더를 확인하세요.","Recording could not finish. Check the recordings folder.")
        NSApp.activate(ignoringOtherApps:true)
        appAlert("spkaloud",detail).runModal()
    }
}
