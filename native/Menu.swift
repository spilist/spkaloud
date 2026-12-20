import AppKit
import AVFoundation
import UniformTypeIdentifiers
import Carbon.HIToolbox

struct ReviewInput: Equatable {
    let id:String
    let revision:String
}

struct Response: Decodable {
    let inputRevision:String?
    var reviewInput:ReviewInput? {
        guard let id, let inputRevision else { return nil }
        return ReviewInput(id:id,revision:inputRevision)
    }
    let gapsMs:[[Int]]?
    let focusMs:Int?
    let intervalMs:Int?
    let soundMs:[[Int]]?
    let levels:[Int?]?
    let ticks:[Tick]?
    let changes:[[Int]]?
    let recent:[Recent]?
    let output:String?
    let includesAudio:Bool?
    let home: String?
    let durationMs: Int?
    let configured: Bool?
    let enabled: Bool?
    let granted: Bool?
    let supported: Bool?
    let video: String?
    let eventLog: String?
    let notes: [String]?
    let level: Int?
    let annotation:String?
    let savedAnnotationMs:Int?
    let peakDbFS:Int?
    let events:[String:Int]?
    let id: String?
    let badge:Bool?
    let microphone: Bool?
    let scope: String?
    let input: String?
    let inputUnavailable:Bool?
    let elapsedMs: Int?
}

#if !FIXTURE
@main
#endif
@MainActor final class Menu: NSObject, NSApplicationDelegate, NSMenuDelegate {
    lazy var item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    private let menu = NSMenu()
    private let cli = Bundle.main.executableURL!.deletingLastPathComponent().appendingPathComponent("spka")
    private var home: URL?
    private var recentEntry: NSMenuItem?
    private var warning: NSMenuItem?
    private var signal: NSMenuItem?
    private let build = [
        Bundle.main.object(forInfoDictionaryKey:"SpkaVersion") as? String,
        Bundle.main.bundleIdentifier?.hasSuffix(".dev") == true ? "Dev" : nil,
        ProcessInfo.processInfo.environment["SPKA_DEBUG"] == "1" ? "Debug" : nil
    ].compactMap { $0 }.joined(separator:" · ")
    private var quietSince = 0.0
    private var checkedStorage = -60.0
    private var lowSpace = false
    private var exporting = false
    private var lastReview:ReviewPosition?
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
    private var copyEntry: NSMenuItem?
    private var lastEntry: NSMenuItem?
    private var busy = false
    private var owned = false
    private var timer: Timer?
    private var noteKey: EventHotKeyRef?
    private(set) var marking = false
    private var stopKey: EventHotKeyRef?
    private var phase: MenuPhase { menuPhase(busy:busy,active:active != nil) }
    private var observed: String?
    private var reviewable: Response? {
        canReview(idle:phase == .idle,observed:observed,saved:latest?.id) ? latest : nil
    }
    private var latest: Response?
    private var level: Int?
    private var savedUntil = 0.0
    private var badge:RecordingBadge?
    #if FIXTURE
    let pasteboard = NSPasteboard.withUniqueName()
    #else
    private let pasteboard = NSPasteboard.general
    #endif
    private var watch: DispatchSourceFileSystemObject?
    private var problem: CaptureIssue?
    private var revision = 0

    static func main() {
        let app = NSApplication.shared
        let delegate = Menu()
        app.delegate = delegate
        withExtendedLifetime(delegate) { app.run() }
    }

    func applicationDidFinishLaunching(_ note: Notification) {
        if CommandLine.arguments.dropFirst().first == "--review" {
            Task {
                do {
                    let summary = try JSONDecoder().decode(Response.self,from:FileHandle.standardInput.readDataToEndOfFile())
                    try await present(summary)
                    NSApp.terminate(nil)
                } catch {
                    alert(error.localizedDescription)
                    exit(1)
                }
            }
            return
        }
        item.button?.font = .monospacedDigitSystemFont(ofSize:NSFont.systemFontSize,weight:.regular)
        item.menu = menu
        menu.delegate = self
        var key = EventTypeSpec(eventClass: OSType(kEventClassKeyboard),eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(), { _, event, _ in
            var hot = EventHotKeyID()
            guard GetEventParameter(event,EventParamName(kEventParamDirectObject),EventParamType(typeEventHotKeyID),nil,MemoryLayout<EventHotKeyID>.size,nil,&hot) == noErr, hot.signature == 0x53504B41 else { return OSStatus(eventNotHandledErr) }
            let id = hot.id
            DispatchQueue.main.async {
                guard let app = NSApp.delegate as? Menu else { return }
                if id == 1 && app.stopKey != nil { app.stop() }
                if id == 2 && app.noteKey != nil { app.annotate() }
            }
            return noErr
        },1,&key,nil,nil)
        Task { [self] in
            do {
                guard let path = try await run(["home"])?.home else { throw Failure("No recordings folder") }
                let home = URL(fileURLWithPath:path)
                self.home = home
                let fd = open(home.path,O_EVTONLY)
                guard fd >= 0 else { throw CocoaError(.fileReadNoPermission) }
                let source = DispatchSource.makeFileSystemObjectSource(fileDescriptor:fd,eventMask:.write,queue:.main)
                source.setEventHandler { [weak self] in self?.refresh() }
                source.setCancelHandler { close(fd) }
                watch = source
                source.resume()
            } catch { alert(error.localizedDescription) }
            refresh()
        }
        render()
        readSettings(CommandLine.arguments.dropFirst().first == "--request-input" ? "on" : nil)
    }

    func menuWillOpen(_ menu:NSMenu) {
        if menu === recentEntry?.submenu {
            guard let home else { return }
            previews = Task {
                for entry in menu.items where !entry.isAlternate {
                    guard !Task.isCancelled else { return }
                    if let row = entry.representedObject as? Recent, entry.image == nil {
                        entry.image = await row.thumbnail(in:home)
                    }
                }
            }
            return
        }
        if !owned && phase == .idle {
            readSettings()
            refreshLast()
        }
    }

    func menuDidClose(_ menu:NSMenu) {
        if menu === recentEntry?.submenu { previews?.cancel() }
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
        let appName = Bundle.main.object(forInfoDictionaryKey:"CFBundleDisplayName") as? String ?? "spkaloud"
        actionEntry?.subtitle = blocked ? label("\(appName) · 입력 모니터링 필요","\(appName) · Input Monitoring required") : nil
        if let entry = actionEntry {
            if blocked && entry.submenu == nil {
                let warning = NSImage(systemSymbolName:"exclamationmark.triangle.fill",accessibilityDescription:entry.subtitle)
                entry.mixedStateImage = warning?.withSymbolConfiguration(.init(paletteColors:[.systemOrange]))
                let options = NSMenu()
                for (title,selector) in [
                    (label("이 앱에 권한 요청…","Request Access for This App…"),#selector(requestInput)),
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
            item.isEnabled = !setting && !exporting
        }
    }

    private func refresh() {
        guard let home, !owned && !busy else { return }
        revision += 1
        let expected = revision
        Task {
            let response = FileManager.default.fileExists(atPath:home.appendingPathComponent(".control").path) ? try? await run(["status"]) : nil
            guard expected == revision && !owned && !busy else { return }
            if response?.id != active?.id { update(response) }
            if response == nil { refreshLast() }
        }
    }

    private func refreshLast() {
        let expected = revision
        let candidate = observed
        Task { [self] in
            let history = try? await run(["recent"])
            var entry:Response?
            if let candidate { entry = try? await run(["inspect",candidate]) }
            guard expected == revision && !owned && phase == .idle else { return }
            populate(history?.recent ?? [])
            let newSave = entry != nil && self.latest == nil && candidate != nil
            latest = entry
            describeLast()
            if newSave, reviewable != nil, let button = item.button {
                let warning = !(entry?.notes ?? []).isEmpty
                button.image = NSImage(systemSymbolName:warning ? "exclamationmark.triangle" : "checkmark.circle.fill",accessibilityDescription:button.toolTip)
                DispatchQueue.main.asyncAfter(deadline:.now()+2) { [weak self] in
                    guard let self, phase == .idle, reviewable?.id == candidate else { return }
                    tick()
                }
            }
        }
    }

    private func run(_ args:[String]) async throws -> Response? {
        let process = Process()
        process.executableURL = cli
        process.arguments = args
        if args.first == "start" {
            var env = ProcessInfo.processInfo.environment
            env["SPKA_MENU_PID"] = String(getpid())
            if !args.contains("--screen-only") { env["SPKA_METER"] = "1" }
            process.environment = env
        }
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
                    var rest = chunk[...]
                    while let end = rest.firstIndex(of:10) {
                        pending.append(rest[..<end])
                        rest = rest[(end+1)...]
                        let line = pending
                        pending = Data()
                        guard let state = try? JSONDecoder().decode(Response.self,from:line) else { continue }
                        if let outcome = state.annotation, outcome != "accepted" {
                            DispatchQueue.main.async {
                                guard self.owned, let id = state.id, self.active?.id == id else { return }
                                self.savedUntil = state.savedAnnotationMs == nil ? 0 : ProcessInfo.processInfo.systemUptime + 1.5
                                if outcome == "failed" { self.alert(label("메모를 열거나 저장하지 못했습니다.","Couldn’t open or save the note.")) }
                                self.tick()
                            }
                            continue
                        }
                        if let level = state.level {
                            DispatchQueue.main.async {
                                guard self.owned && self.active != nil else { return }
                                if (level > 1) != ((self.level ?? 0) > 1) { self.quietSince = ProcessInfo.processInfo.systemUptime }
                                self.level = level
                                self.tick()
                            }
                            continue
                        }
                        last = state
                        if args.first == "start", state.elapsedMs != nil {
                            DispatchQueue.main.async {
                                self.busy = false
                                self.update(state)
                            }
                        }
                    }
                    pending.append(rest)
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
        if response?.id != active?.id {
            if let id = response?.id {
                observed = id
                latest = nil
                problem = nil
            }
            level = nil
            savedUntil = 0
            quietSince = ProcessInfo.processInfo.systemUptime
            checkedStorage = -60
            began = ProcessInfo.processInfo.systemUptime - Double(response?.elapsedMs ?? 0)/1000
        }
        active = response
        timer?.invalidate()
        releaseRecordingKeys()
        if response != nil {
            let ticker = Timer(timeInterval:1,repeats:true) { _ in
                MainActor.assumeIsolated { (NSApp.delegate as? Menu)?.tick() }
            }
            RunLoop.main.add(ticker,forMode:.common)
            timer = ticker
            #if !FIXTURE
            if !NSWorkspace.shared.isVoiceOverEnabled {
                func register(_ code:Int,_ id:UInt32) -> EventHotKeyRef? {
                    var key:EventHotKeyRef?
                    let status = RegisterEventHotKey(UInt32(code),UInt32(controlKey | optionKey),
                        EventHotKeyID(signature:0x53504B41,id:id),GetApplicationEventTarget(),OptionBits(kEventHotKeyExclusive),&key)
                    return status == noErr ? key : nil
                }
                stopKey = register(kVK_ANSI_S,1)
                noteKey = register(kVK_ANSI_A,2)
            }
            #endif
        }
        render()
    }

    private func releaseRecordingKeys() {
        if let stopKey { UnregisterEventHotKey(stopKey) }
        if let noteKey { UnregisterEventHotKey(noteKey) }
        stopKey = nil
        noteKey = nil
    }

    private func tick() {
        guard let button = item.button else { return }
        let showBadge = owned && phase == .recording && active?.badge == true && !NSMenu.menuBarVisible()
        if !showBadge {
            badge?.orderOut(nil)
            badge = nil
        }
        guard active != nil else {
            button.title = ""
            button.image = problem == nil && (reviewable?.notes ?? []).isEmpty ? Mark.idle : NSImage(systemSymbolName:"exclamationmark.triangle",accessibilityDescription:problem?.localizedDescription ?? button.toolTip)
            return
        }
        let now = ProcessInfo.processInfo.systemUptime
        let t = max(0,Int(now - began))
        let hint = noteKey == nil ? "" : label("  메모 ⌃⌥A","  Note ⌃⌥A")
        let title = String(format:" %02d:%02d",t/60,t%60) + hint
        if button.title != title { button.title = title }
        if now-checkedStorage >= 10, let home {
            checkedStorage = now
            let bytes = try? home.resourceValues(forKeys:[.volumeAvailableCapacityKey]).volumeAvailableCapacity
            lowSpace = bytes.map { $0 < 256*1024*1024 } ?? false
        }
        if let signal {
            let status = level.map { $0 > 1 ? label("마이크 입력 감지","Mic signal detected") : label("마이크 입력이 작음","Low mic signal") } ?? label("마이크 입력 확인 중…","Checking mic signal…")
            if signal.title != status { signal.title = status }
        }
        let quiet = owned && active?.microphone == true && (level ?? 0) <= 1 && now-quietSince > 30
        let message = lowSpace ? label("저장 공간 256MB 미만","Under 256 MB free") :
            quiet ? label("30초간 마이크 입력이 매우 작음","Very little mic signal for 30s") : nil
        warning?.isHidden = message == nil
        warning?.title = message ?? ""
        if let message {
            button.toolTip = message
            button.image = NSImage(systemSymbolName:"exclamationmark.triangle.fill",accessibilityDescription:message)
        } else if marking {
            button.toolTip = label("메모 준비 중…","Preparing note…")
            button.image = NSImage(systemSymbolName:"pencil.tip",accessibilityDescription:button.toolTip)
        } else if now < savedUntil {
            let saved = label("메모 저장됨","Note saved")
            button.toolTip = saved
            button.image = NSImage(systemSymbolName:"checkmark.circle.fill",accessibilityDescription:saved)
        } else {
            button.toolTip = noteKey == nil ? active?.scope : label("⌃⌥A로 이 장면에 메모","⌃⌥A to annotate this frame")
            button.image = Mark.recording[NSWorkspace.shared.accessibilityDisplayShouldReduceMotion ? 8 : level ?? 8]
        }
        if showBadge {
            if badge == nil { badge = RecordingBadge() }
            badge?.show(title,warning:message,saved:now < savedUntil)
        }
    }

    private func render() {
        menu.removeAllItems()
        signal = nil
        micEntry = nil
        actionEntry = nil
        copyEntry = nil
        lastEntry = nil
        warning = nil
        recentEntry = nil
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
        switch phase {
        case .preparing, .saving:
            _ = add(phase == .preparing ? label("녹화 준비 중…","Preparing…") : label("저장 중…","Saving…"))
        case .recording:
            guard let active else { return }
            let name = active.scope.flatMap(Target.init(rawValue:))?.name ?? "spkaloud"
            let mic = active.microphone == true ? label("마이크 켜짐","Mic On") : label("마이크 꺼짐","Mic Off")
            let inputs = ["commands":label("조작 기록","Interactions"),"pointer":label("포인터만","Pointer Only")]
            let input = active.inputUnavailable == true ? label("조작 기록 불가","Interactions Unavailable") :
                inputs[active.input ?? ""] ?? label("조작 기록 꺼짐","Interactions Off")
            let summary = [name,mic,input].joined(separator:" · ")
            menu.addItem(.sectionHeader(title:summary))
            item.button?.toolTip = summary
            if owned && active.microphone == true { signal = add("") }
            warning = add("")
            tick()
            func command(_ title:String,_ action:Selector,_ key:String,_ registered:Bool) -> NSMenuItem {
                let entry = add(title,action)
                if registered {
                    entry.keyEquivalent = key
                    entry.keyEquivalentModifierMask = [.control,.option]
                } else if !NSWorkspace.shared.isVoiceOverEnabled {
                    entry.subtitle = "⌃⌥" + key.uppercased() + label(" 사용 불가"," unavailable")
                }
                return entry
            }
            _ = command(label("이 장면에 메모…","Annotate Frame…"),#selector(annotate),"a",noteKey != nil)
            command(label("녹화 중지","Stop Recording"),#selector(stop),"s",stopKey != nil).toolTip = build
        case .idle:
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
        if phase == .idle {
            copyEntry = add(label("원본 검토 요청 복사","Copy Original Review Request"),#selector(copyOriginal))
            lastEntry = add(label("녹화 검토…","Review Recording…"),#selector(openLast))
            recentEntry = add(label("최근 녹화","Recent Recordings"))
            recentEntry?.isHidden = true
            _ = add(label("영상 또는 폴더 열기…","Open Movie or Folder…"),#selector(openRecording))
            describeLast()
        }
        _ = add(label("녹화 폴더 열기","Show Recordings"),#selector(folder))
        if !owned && !busy { add(label("spkaloud 종료","Quit spkaloud"),#selector(quit)).subtitle = build }
    }

    private func describeLast() {
        for row in menu.items where row.action == #selector(start(_:)) { row.isEnabled = !setting && !exporting }
        copyEntry?.isHidden = reviewable == nil
        copyEntry?.isEnabled = !exporting
        lastEntry?.isHidden = reviewable == nil
        lastEntry?.isEnabled = !exporting
        lastEntry?.subtitle = nil
        let messages = [
            "micGap":label("마이크 입력 끊김","Microphone gap"),
            "highMic":label("음량이 계속 높음","Sustained high peaks"),
            "quietStretch":label("긴 저음량 구간","Long quiet stretch"),
            "quietMic":label("마이크 소리가 매우 작음","Very low microphone signal"),
            "unmeasuredMic":label("음량 확인 필요","Check microphone level"),
            "inputUnavailable":label("조작 기록을 시작하지 못함","Interactions unavailable"),
            "noPointerEvents":label("포인터 기록 없음","No pointer events"),
            "checkEventLog":label("조작 기록 파일 확인 필요","Check the event log"),
            "droppedVideo":label("일부 프레임 누락","Some frames dropped")
        ]
        let notes = latest?.notes?.compactMap { messages[$0] } ?? []
        guard let latest = latest?.id else { return }
        let id = DateFormatter()
        id.locale = Locale(identifier:"en_US_POSIX")
        id.dateFormat = "yyyy-MM-dd-HH-mm-ss-SSS"
        if let date = id.date(from:latest) {
            let formatter = DateFormatter()
            formatter.doesRelativeDateFormatting = true
            formatter.dateStyle = .short
            formatter.timeStyle = .short
            var facts:[String] = []
            if let recording = reviewable {
                if recording.microphone == false { facts.append(label("마이크 꺼짐","Mic off")) }
                else if let db = recording.peakDbFS, db >= -50 { facts.append(label("마이크 입력 감지","Mic signal detected")) }
                if let count = recording.events?["annotations"], count>0 { facts.append(label("메모 ","Notes ")+String(count)) }
            }
            let length = reviewable?.durationMs.map { String(format:"%d:%02d",$0/60000,$0/1000%60) }
            lastEntry?.subtitle = ([formatter.string(from:date)] + [length].compactMap{$0} + notes + facts).joined(separator:" · ")
            if phase == .idle {
                let peak = reviewable?.peakDbFS.map { label("최대 ","Peak ")+String($0)+" dBFS" }
                item.button?.toolTip = ([label("녹화 저장됨","Recording saved")] + [length,peak].compactMap{$0} + notes + facts).joined(separator:" · ")
            }
        }
    }

    private var previews:Task<Void,Never>?

    private func populate(_ rows:[Recent]) {
        previews?.cancel()
        let list = NSMenu()
        for row in rows {
            let entry = list.addItem(withTitle:String(row.id.prefix(10))+"   "+row.id.dropFirst(11).prefix(8).replacingOccurrences(of:"-",with:":"),action:#selector(selectRecent(_:)),keyEquivalent:"")
            entry.target = self
            entry.representedObject = row
            guard let duration = row.durationMs else {
                entry.subtitle = label("복구 시도…","Attempt Recovery…")
                continue
            }
            let scope = row.scope.flatMap(Target.init(rawValue:))?.name
            entry.subtitle = ([String(format:"%d:%02d",duration/60000,duration/1000%60)] + [scope].compactMap{$0}).joined(separator:" · ")
            let copy = list.addItem(withTitle:label("원본 검토 요청 복사","Copy Original Review Request"),action:#selector(copyOriginal),keyEquivalent:"")
            copy.subtitle = entry.title
            copy.isAlternate = true
            copy.keyEquivalentModifierMask = .option
            copy.target = self
            copy.representedObject = row
        }
        list.delegate = self
        recentEntry?.toolTip = label("⌥ 키를 누르면 원본 검토 요청을 복사합니다","Hold ⌥ to copy an original review request")
        recentEntry?.submenu = list
        recentEntry?.isEnabled = !rows.isEmpty
        recentEntry?.isHidden = rows.isEmpty
    }

    @objc private func selectRecent(_ sender:NSMenuItem) {
        guard let row = sender.representedObject as? Recent else { return }
        if row.durationMs != nil { reviewFile(row.id); return }
        guard phase == .idle && !exporting else { return }
        let save = NSSavePanel()
        save.title = label("재생 가능한 부분을 새 파일로 복구","Recover Playable Portion to a New File")
        save.nameFieldStringValue = row.id+"-recovered.mp4"
        guard save.runModal() == .OK, let output = save.url else { return }
        Task {
            do {
                _ = try await run(["recover",row.id,output.path])
                reviewFile(output.path)
            } catch { alert(error.localizedDescription) }
        }
    }

    static func recordingPanel() -> NSOpenPanel {
        let open = NSOpenPanel()
        open.canChooseDirectories = true
        open.allowedContentTypes = [.mpeg4Movie,.quickTimeMovie,.folder]
        return open
    }

    @objc private func openRecording() {
        guard phase == .idle && !exporting else { return }
        let open = Self.recordingPanel()
        guard open.runModal() == .OK, let file = open.url else { return }
        reviewFile(file.resolvingSymlinksInPath().path)
    }

    @objc private func openLast() {
        if let id = reviewable?.id { reviewFile(id) }
    }

    @objc private func copyOriginal(_ sender:NSMenuItem) {
        let chosen = (sender.representedObject as? Recent)?.id
        guard let id = chosen ?? reviewable?.id, phase == .idle, !exporting else { return }
        exporting = true
        describeLast()
        Task {
            defer { exporting = false; describeLast() }
            do {
                guard let entry = try await run(["inspect",id]), entry.id == id,
                      canReview(idle:phase == .idle,observed:chosen ?? reviewable?.id,saved:entry.id), let path = entry.video else { return }
                copyRequest(URL(fileURLWithPath:path).deletingLastPathComponent().path,includesAudio:entry.microphone == true)
            } catch { alert(error.localizedDescription) }
        }
    }

    private func copyRequest(_ output:String, includesAudio:Bool, audioOnly:Bool = false) {
        let request:String
        if audioOnly {
            request = label(
                "이 Mac에서 아래 음성만 직접 듣고 피드백을 시각과 함께 정리해 줘. 외부로 전송하지 마. 화면과 조작은 확인할 수 없으니 구분해 줘.",
                "Listen to this local audio file only. Keep it offline. Summarize feedback with timestamps and distinguish what cannot be verified without the screen or events.")
        } else {
            let task = includesAudio ? label("실제로 들리는 말과 전후 화면","audible feedback and surrounding frames") : label("화면 변화","visible changes on screen")
            let review = label(
                "이 Mac에서 아래 자료만 검토해 줘. 외부로 전송하지 마. spka review로 구간마다 \(task)를 확인하고 문제별 시각과 spka open 명령을 알려 줘. 건너뛴 구간과 확인하지 못한 내용은 구분해 줘. 수정 후 같은 동작을 재현해 비교해 줘.",
                "Review only this local input offline. Use spka review to check \(task) on each page. Cite times, spka open commands and any gaps. After a fix, reproduce the interaction and compare.")
            request = review+"\n"+label("로컬 CLI 경로","Local CLI path")+" · "+cli.path
        }
        pasteboard.clearContents()
        if !pasteboard.setString(request+"\n"+output,forType:.string) {
            alert(label("복사하지 못했습니다.","Couldn’t copy the request."))
        }
    }

    func save(_ input:ReviewInput,_ choice:(args:[String],path:String,copy:Bool)) async throws -> URL {
        guard let result = try await run(choice.args+["--if-revision",input.revision]),
              canReview(idle:phase == .idle,observed:input,saved:result.reviewInput),
              let output = result.output, output == choice.path, let audio = result.includesAudio else {
            throw Failure(label("저장 결과를 확인하지 못했습니다. 저장 위치를 확인하세요.","Couldn’t verify the saved excerpt. Check the destination."))
        }
        if choice.copy { copyRequest(output,includesAudio:audio,audioOnly:choice.args[0] == "audio") }
        return URL(fileURLWithPath:output)
    }

    func timeline(_ id:String) async throws -> Response? {
        guard let summary = try await run(["timeline",id]),
              canReview(idle:phase == .idle,observed:id,saved:summary.id) else { return nil }
        return summary
    }

    private func reviewFile(_ id:String) {
        guard phase == .idle && !exporting else { return }
        exporting = true
        describeLast()
        Task {
            defer { exporting = false; describeLast() }
            do {
                guard let summary = try await timeline(id) else { return }
                try await present(summary)
            } catch { alert(error.localizedDescription) }
        }
    }

    private func present(_ summary:Response) async throws {
        guard let picker = RangePicker(summary,resume:lastReview) else { throw Failure("Recording unavailable") }
        let choice = await picker.choose()
        lastReview = picker.position
        guard let choice, phase == .idle else { return }
        let output = try await save(picker.input,choice)
        NSWorkspace.shared.activateFileViewerSelecting([output])
    }

    @objc private func start(_ sender:NSMenuItem) {
        guard !owned, !setting, !exporting, phase == .idle, let scope = sender.representedObject as? String else { return }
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
        revision += 1
        observed = nil
        problem = nil
        latest = nil
        owned = true
        busy = true
        render()
        Task {
            do {
                _ = try await run(args)
            } catch {
                observed = nil
                problem = (error as? CaptureIssue) ?? (active == nil ? .failed : .interrupted)
            }
            busy = false
            owned = false
            update(nil)
            refresh()
            readSettings()
        }
    }

    @objc private func annotate() {
        guard phase == .recording, let id = active?.id, !marking else { return }
        marking = true
        tick()
        Task {
            defer { marking = false; tick() }
            do { _ = try await run(["annotate",id]) }
            catch { alert(error.localizedDescription) }
        }
    }

    @objc private func stop() {
        guard phase == .recording, let id = active?.id else { return }
        releaseRecordingKeys()
        busy = true
        render()
        Task {
            do {
                _ = try await run(["stop",id])
                if !owned && active?.id == id {
                    busy = false
                    update(nil)
                    refresh()
                }
            } catch {
                guard active?.id == id else { return }
                busy = false
                update(active)
                refresh()
                alert(label("녹화 중지를 확인하지 못했습니다. 시간이 계속 흐르면 다시 중지하세요.","Couldn’t confirm the stop request. If the timer is still running, stop again."))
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

    @objc private func requestInput() { readSettings("on") }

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
    @objc private func folder() { if let home { NSWorkspace.shared.open(home) } }
    @objc private func quit() { NSApp.terminate(nil) }

    private func alert(_ message:String) {
        let lines = message.split(separator:"\n").filter { !$0.hasPrefix("Recording (") }
        let detail = lines.first.map(String.init) ?? label("녹화를 완료하지 못했습니다. 녹화 폴더를 확인하세요.","Recording could not finish. Check the recordings folder.")
        NSApp.activate(ignoringOtherApps:true)
        appAlert("spkaloud",detail).runModal()
    }
}
