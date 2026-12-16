import AppKit

@main @MainActor struct MenuFlow {
    static func main() {
        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)
        let delegate = Menu()
        app.delegate = delegate
        DispatchQueue.global().asyncAfter(deadline:.now()+20) { exit(3) }
        Task {
            @MainActor func find(_ prefix:String) async -> (NSMenu,Int) {
                while true {
                    if let menu = delegate.item.menu, let index = menu.items.firstIndex(where: { $0.title.hasPrefix(prefix) }) {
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
            await click("앱 전체")
            _ = await find("앱 · 마이크 켜짐")
            await click("순간 표시")
            _ = await find("마지막 표시")
            await click("녹화 중지")
            _ = await find("저장 완료")
            let external = Process()
            external.executableURL = Bundle.main.executableURL!.deletingLastPathComponent().appendingPathComponent("spka")
            external.arguments = ["start","--app","Jangpyo","--screen-only"]
            do { try external.run() } catch { exit(4) }
            _ = await find("앱 · 마이크 꺼짐")
            await click("녹화 중지")
            _ = await find("앱 전체")
            external.waitUntilExit()
            guard external.terminationStatus == 0 else { exit(5) }
            print("Menu completed")
            exit(0)
        }
        withExtendedLifetime(delegate) { app.run() }
    }
}
