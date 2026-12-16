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
                precondition(!menu.items.contains { !$0.isHidden && $0.title == label("검토 요청 복사","Copy Review Request") })
                let options = row.submenu!
                let disable = options.indexOfItem(withTitle:label("조작 기록 끄기","Turn Off Interactions"))
                precondition(disable >= 0)
                options.performActionForItem(at:disable)
                let (updated,i) = await find(actions,state:.off)
                precondition(updated.items[i].subtitle == nil && updated.items[i].submenu == nil)
                await click(microphone)
                let (micMenu,idx) = await find(microphone,state:.mixed)
                precondition(micMenu.items[idx].subtitle != nil)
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
            await click(label("선택 영역…","Selected Portion…"))
            _ = await find(label("화면 기록 설정…","Screen Recording Settings…"))
            let (failed,_) = await find(recent)
            precondition(!failed.items.contains { !$0.isHidden && $0.title == label("검토 요청 복사","Copy Review Request") })
            precondition(NSApp.modalWindow == nil)
            await click(Target.app.title)
            _ = await find(label("앱 · 마이크 켜짐","Application · Mic On"))
            await click(label("녹화 중지","Stop Recording"))
            _ = await find(label("최근 녹화 열기","Open Last Recording"))
            await click(label("검토 요청 복사","Copy Review Request"))
            while delegate.pasteboard.string(forType:.string) == nil { try? await Task.sleep(for:.milliseconds(20)) }
            let request = delegate.pasteboard.string(forType:.string)!
            let lines = request.components(separatedBy:"\n")
            precondition(lines.count == 4)
            let folder = URL(fileURLWithPath:lines[1]).deletingLastPathComponent()
            let id = folder.lastPathComponent
            precondition(lines[3] == "spka overview "+id)
            let manifest = try! Data(contentsOf:folder.appendingPathComponent("manifest.json"))
            let summary = try! JSONSerialization.jsonObject(with:manifest) as! [String:Any]
            precondition(summary["id"] as? String == id)
            for (index,file,key) in [(1,"recording.mp4","bytes"),(2,"events.jsonl","eventBytes")] {
                let path = folder.appendingPathComponent(file)
                precondition(lines[index] == path.path)
                let size = try! path.resourceValues(forKeys:[.fileSizeKey]).fileSize
                precondition(size != nil && size == summary[key] as? Int)
            }
            let sheet = URL(fileURLWithPath:ProcessInfo.processInfo.environment["SPKA_HOME"]!).appendingPathComponent("overview.png")
            let (picker,start,end,type) = RangePicker.layout(sheet,5000,true)
            picker.layout()
            precondition(picker.accessoryView!.frame.height > 200 && type.numberOfItems == 2)
            precondition(start.stringValue == "0:00" && end.stringValue == "0:05.000")
            delegate.pasteboard.releaseGlobally()
            let external = Process()
            external.executableURL = Bundle.main.executableURL!.deletingLastPathComponent().appendingPathComponent("spka")
            external.arguments = ["start","--app","org.example.synthetic","--screen-only"]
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
