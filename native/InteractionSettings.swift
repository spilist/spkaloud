import AppKit

@MainActor enum InteractionSettings {
    private static let key = "feedbackActions"
    private static let accepted = "feedbackConsent"
    #if FIXTURE
    private static let settings = UserDefaults(suiteName:"com.spilist.spkaloud.test." + URL(fileURLWithPath:ProcessInfo.processInfo.environment["SPKA_HOME"]!).lastPathComponent)!
    #else
    private static let settings = UserDefaults.standard
    #endif

    static var enabled: Bool { settings.bool(forKey:key) }

    static var granted: Bool {
        #if FIXTURE
        return ProcessInfo.processInfo.environment["NO_PERMISSION"] == nil
        #else
        return CGPreflightListenEventAccess()
        #endif
    }

    static var supported: Bool {
        if #available(macOS 15.2,*) { return true }
        return false
    }

    static func consentAlert() -> NSAlert {
        let alert = NSAlert()
        let folder = Bundle.main.executableURL!.deletingLastPathComponent()
        for url in [folder.deletingLastPathComponent().appendingPathComponent("Resources/spkaloud.icns"),folder.appendingPathComponent("spkaloud.icns")] {
            if let image = NSImage(contentsOf:url) {
                alert.icon = image
                break
            }
        }
        alert.messageText = label("조작 기록을 포함할까요?", "Include interactions?")
        alert.informativeText = label("클릭·스크롤과 일부 편집 명령, 타이핑 여부를 기록합니다. 입력한 글자와 클립보드 내용은 조작 기록에 남기지 않습니다.", "Record pointer activity in the selected area. App and window recordings can also include editing commands and typing activity. Typed text and clipboard contents stay out of the event log.")
        alert.addButton(withTitle:label("허용","Allow"))
        alert.addButton(withTitle:label("건너뛰기","Skip")).keyEquivalent = "\u{1b}"
        return alert
    }

    private static func setEnabled(_ requested:Bool) {
        if enabled { settings.set(true,forKey:accepted) }
        var next = requested
        if requested && !settings.bool(forKey:accepted) {
            #if FIXTURE
            next = true
            #else
            NSApp.activate(ignoringOtherApps:true)
            next = consentAlert().runModal() == .alertFirstButtonReturn
            #endif
            if next { settings.set(true,forKey:accepted) }
        }
        settings.set(next,forKey:key)
        #if !FIXTURE
        if next && !granted { _ = CGRequestListenEventAccess() }
        #endif
    }

    static func prepare() -> Bool {
        if settings.object(forKey:key) == nil { setEnabled(true) }
        return enabled && granted
    }

    static func command(_ action:String) throws {
        if action == "off" { setEnabled(false) }
        if action == "on" && supported { setEnabled(true) }
        let data = try JSONSerialization.data(withJSONObject:["enabled":enabled,"granted":granted,"supported":supported,"configured":settings.object(forKey:key) != nil])
        print(String(decoding:data,as:UTF8.self))
    }
}
