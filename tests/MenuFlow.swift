import AppKit

@main @MainActor struct MenuFlow {
    static func main() {
        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)
        let delegate = Menu()
        app.delegate = delegate
        DispatchQueue.global().asyncAfter(deadline:.now()+20) { exit(3) }
        Task {
            @MainActor func find(_ prefix:String, state:NSControl.StateValue? = nil) async -> (NSMenu,Int) {
                while true {
                    if let menu = delegate.item.menu, let index = menu.items.firstIndex(where: { !$0.isHidden && $0.title.hasPrefix(prefix) && (state == nil || ($0.isEnabled && $0.state == state)) }) {
                        return (menu,index)
                    }
                    try? await Task.sleep(for:.milliseconds(50))
                }
            }
            @MainActor func click(_ label:String) async {
                let (menu,index) = await find(label)
                print("Menu",label)
                fflush(stdout)
                menu.performActionForItem(at:index)
            }
            let actions = label("조작 기록","Interactions")
            let microphone = label("마이크","Microphone")
            let recent = label("최근 녹화 열기","Open Last Recording")
            if ProcessInfo.processInfo.environment["REOPEN"] != nil {
                _ = await find(microphone,state:.off)
                let (menu,index) = await find(actions,state:.mixed)
                let row = menu.items[index]
                precondition(row.subtitle == label("입력 모니터링 접근 불가","Input Monitoring unavailable"))
                precondition(row.mixedStateImage != nil)
                precondition(!menu.items.contains { $0.title.contains(label("입력 모니터링","Input Monitoring")) })
                _ = await find(recent)
                let options = row.submenu!
                let disable = options.indexOfItem(withTitle:label("조작 기록 끄기","Turn Off Interactions"))
                precondition(disable >= 0)
                options.performActionForItem(at:disable)
                let (updated,i) = await find(actions,state:.off)
                precondition(updated.items[i].subtitle == nil && updated.items[i].submenu == nil)
                await click(microphone)
                _ = await find(microphone,state:.on)
                let testDomain = "com.spilist.spkaloud.test." + URL(fileURLWithPath:ProcessInfo.processInfo.environment["SPKA_HOME"]!).lastPathComponent
                UserDefaults.standard.removePersistentDomain(forName:testDomain)
                print("Restart and denied permissions verified")
                exit(0)
            }
            _ = await find(actions,state:.off)
            await click(actions)
            _ = await find(actions,state:.on)
            await click(actions)
            _ = await find(actions,state:.off)
            await click(actions)
            _ = await find(actions,state:.on)
            if ProcessInfo.processInfo.environment["MENU_CASES"] != nil {
                for target in [Target.window,.display,.region] {
                    await click(target.title)
                    _ = await find(Target.app.title)
                    precondition(NSApp.modalWindow == nil)
                }
                _ = await find(CaptureIssue.screen.localizedDescription)
                _ = await find(label("화면 기록 설정…","Screen Recording Settings…"))
            }
            await click(Target.app.title)
            _ = await find(label("앱 · 마이크 켜짐","Application · Mic On"))
            let width = delegate.item.button?.title.count
            await click(label("북마크 추가","Add Bookmark"))
            _ = await find(label("최근 북마크","Last Bookmark"))
            precondition(width == delegate.item.button?.title.count)
            await click(label("녹화 중지","Stop Recording"))
            _ = await find(label("최근 녹화 열기","Open Last Recording"))
            let external = Process()
            external.executableURL = Bundle.main.executableURL!.deletingLastPathComponent().appendingPathComponent("spka")
            external.arguments = ["start","--app","Jangpyo","--screen-only"]
            do { try external.run() } catch { exit(4) }
            _ = await find(label("앱 · 마이크 꺼짐","Application · Mic Off"))
            await click(label("녹화 중지","Stop Recording"))
            _ = await find(label("앱…","Application…"))
            external.waitUntilExit()
            guard external.terminationStatus == 0 else { exit(5) }
            await click(microphone)
            _ = await find(microphone,state:.off)
            print("Menu completed")
            exit(0)
        }
        withExtendedLifetime(delegate) { app.run() }
    }
}
