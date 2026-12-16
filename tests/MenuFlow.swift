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
            await click(label("앱…","Application…"))
            _ = await find(label("앱 · 마이크 켜짐","Application · Mic On"))
            await click(label("북마크 추가","Add Bookmark"))
            _ = await find(label("최근 북마크","Last Bookmark"))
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
            print("Menu completed")
            exit(0)
        }
        withExtendedLifetime(delegate) { app.run() }
    }
}
