import AppKit
import AVFoundation

@main @MainActor struct MenuFlow {
    static func checkReplies() {
        func input(_ data:String) -> FileHandle {
            let pipe = Pipe()
            pipe.fileHandleForWriting.write(Data(data.utf8))
            pipe.fileHandleForWriting.closeFile()
            return pipe.fileHandleForReading
        }
        let replies = """
        {"id":"합성","elapsedMs":10}
        {"level":7}
        {"id":"합성","annotation":"saved","savedAnnotationMs":40}
        {"id":"합성","durationMs":100}

        """
        precondition(clockLabel(1958) == "00:01.958" && clockLabel(3_601_958) == "60:01.958")
        precondition(durationLabel(2700) == label("2.7초","2.7s"))
        precondition(durationLabel(1) == label("0.001초","0.001s"))
        precondition(durationLabel(60_000) == label("1분","1m"))
        precondition(durationLabel(3_750_004) == label("1시간 2분 30.004초","1h 2m 30.004s"))
        precondition(durationLabel(480,exact:false) == label("1초 미만","Under 1s"))
        precondition(RecordingLabel.title("/tmp/example.mov") == "example.mov")
        let session = "2026-12-17-06-04-46-633"
        precondition(RecordingLabel.title("/tmp/"+session) == RecordingLabel.title(session))
        precondition(RecordingLabel.details(5000,nil) == durationLabel(5000))
        var updates = [Response]()
        let final = Response.readSession(input(replies)) { updates.append($0) }
        precondition(updates.count == 4 && updates[0].elapsedMs == 10 && updates[1].level == 7)
        precondition(updates[2].savedAnnotationMs == 40 && final?.durationMs == 100)
        precondition((try? Response.read(input(replies))) == nil)
        let timeline = """
        {"ticks":[{"ms":1,"kind":"drag"},{"ms":2,"kind":"host","name":"annotation"},
                  {"ms":2,"kind":"annotation","text":"여기"},{"ms":3,"kind":"click"}]}
        """
        let ticks = try! Response.read(input(timeline)).ticks!
        precondition(ticks.map(\.kind) == [.drag,.host,.annotation,.action])
        precondition(ticks[1].name == "annotation" && ticks[1].note == nil)
        precondition(ticks[2].note?.ms == 2 && ticks[2].note?.text == "여기")
    }

    static func main() {
        checkReplies()
        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)
        let delegate = Menu()
        app.delegate = delegate
        let watchdog = DispatchSource.makeTimerSource(queue:.global())
        watchdog.setEventHandler { exit(3) }
        watchdog.schedule(deadline:.now()+180)
        watchdog.activate()
        Task {
            if CommandLine.arguments.dropFirst().first == "--listening" {
                try! await checkPlayback(delegate)
                delegate.pasteboard.releaseGlobally()
                exit(0)
            }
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
                watchdog.schedule(deadline:.now()+180)
                print("Menu",label)
                fflush(stdout)
                menu.performActionForItem(at:index)
            }
            let open = Menu.recordingPanel()
            precondition(open.canChooseDirectories && open.canChooseFiles && open.allowedContentTypes.contains(.folder))
            let actions = label("조작 기록","Interactions")
            let microphone = label("마이크","Microphone")
            let recent = label("최근 녹화","Recent Recordings")
            if ProcessInfo.processInfo.environment["REOPEN"] != nil {
                _ = await find(microphone,state:.off)
                let (menu,index) = await find(actions,state:.mixed)
                let row = menu.items[index]
                precondition(row.subtitle == label("spkaloud · 입력 모니터링 필요","spkaloud · Input Monitoring required"))
                precondition(row.mixedStateImage != nil)
                precondition(!menu.items.contains { $0.title.contains(label("입력 모니터링","Input Monitoring")) })
                _ = await find(recent)
                precondition(!menu.items.contains { !$0.isHidden && $0.title == label("녹화 검토…","Review Recording…") })
                let options = row.submenu!
                let retryTitle = label("이 앱에 권한 요청…","Request Access for This App…")
                let retry = options.indexOfItem(withTitle:retryTitle)
                precondition(retry >= 0 && !options.items[retry].isHidden)
                let completed = delegate.settingsCompletions
                options.performActionForItem(at:retry)
                await waitUntil { delegate.settingsCompletions > completed }
                let notice = label("입력 모니터링이 아직 허용되지 않았습니다. 시스템 설정에서 이 앱을 확인한 뒤 다시 실행하세요.",
                    "Input Monitoring is still unavailable for this app. Check System Settings and relaunch.")
                precondition(delegate.notices == [notice])
                let (failedMenu,failedIndex) = await find(actions,state:.mixed)
                let failedOptions = failedMenu.items[failedIndex].submenu!
                let hiddenRetry = failedOptions.indexOfItem(withTitle:retryTitle)
                precondition(hiddenRetry >= 0 && failedOptions.items[hiddenRetry].isHidden)
                for title in [label("시스템 설정 열기…","Open System Settings…"),label("Finder에서 이 앱 보기","Show This App in Finder"),label("조작 기록 끄기","Turn Off Interactions")] {
                    let index = failedOptions.indexOfItem(withTitle:title)
                    precondition(index >= 0 && !failedOptions.items[index].isHidden)
                }
                let refreshed = delegate.settingsCompletions
                delegate.menuWillOpen(failedMenu)
                await waitUntil { delegate.settingsCompletions > refreshed }
                precondition(delegate.notices == [notice])
                let (afterMenu,afterIndex) = await find(actions,state:.mixed)
                let afterOptions = afterMenu.items[afterIndex].submenu!
                precondition(afterOptions.items[afterOptions.indexOfItem(withTitle:retryTitle)].isHidden)
                let disable = afterOptions.indexOfItem(withTitle:label("조작 기록 끄기","Turn Off Interactions"))
                precondition(disable >= 0)
                afterOptions.performActionForItem(at:disable)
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
            precondition(!failed.items.contains { !$0.isHidden && $0.title == label("녹화 검토…","Review Recording…") })
            precondition(NSApp.modalWindow == nil)
            precondition(!failed.items.contains { $0.action == NSSelectorFromString("annotate") })
            await click(Target.app.title)
            _ = await find(label("앱 · 마이크 켜짐","Application · Mic On"))
            await click(label("이 장면에 메모…","Add Note…"))
            await waitUntil { !delegate.marking }
            await click(label("녹화 중지","Stop Recording"))
            let (last,lastIndex) = await find(label("녹화 검토…","Review Recording…"))
            let (history,index) = await find(recent)
            let selection = history.items[index].submenu!.items.first!.representedObject as! Recent
            let details = RecordingLabel.details(selection.durationMs!,selection.bytes)
            precondition(selection.bytes! > 0 && history.items[index].submenu!.items.first!.subtitle!.contains(details))
            precondition(last.items[lastIndex].subtitle!.contains(details))
            await click(label("원본 검토 요청 복사","Copy Original Review Request"))
            await waitUntil { delegate.pasteboard.string(forType:.string) != nil }
            let original = delegate.pasteboard.string(forType:.string)!.split(separator:"\n").last!
            let args = try! JSONDecoder().decode([String].self,from:Data(original.utf8))
            let input = selection.reviewInput!
            precondition(args.count == 6 && args[0].hasSuffix("/spka") && args[1] == "review")
            precondition(args[2].hasSuffix("/"+selection.id) && args.suffix(3) == ["--if-revision",input.revision,"--all"])
            precondition(history.items[index].submenu!.items[1].representedObject as? ReviewInput == input)
            delegate.pasteboard.clearContents()
            let preview = await selection.thumbnail(in:URL(fileURLWithPath:ProcessInfo.processInfo.environment["SPKA_HOME"]!))
            precondition(preview != nil)
            let summary = try! await delegate.timeline(selection.id,expected:input)!
            let picker = RangePicker(summary)!
            let panel = picker.panel
            precondition(summary.bytes == selection.bytes && panel.subtitle == details)
            precondition(panel.title != selection.id && panel.title == history.items[index].submenu!.items.first!.title)
            panel.contentView!.layoutSubtreeIfNeeded()
            let track = picker.track
            track.zoom(2,at:track.bounds.midX)
            precondition(track.span == 2500 && track.origin == 1250)
            track.zoom(0,at:0)
            let previewCheck = Task { @MainActor in
                while !panel.isVisible { await Task.yield() }
                track.zoom(2,at:8)
                track.hover?(500,70)
                track.hover?(2200,160)
                let image = panel.contentView!.subviews.compactMap { $0 as? NSImageView }.first!
                await waitUntil { !image.isHidden }
                precondition(!image.isHidden && image.image != nil && image.frame.midX > 150)
                precondition(image.subviews.compactMap { $0 as? NSTextField }.first?.stringValue == "00:02.200")
                let reference = AVAssetImageGenerator(asset:localMovie(summary.video!))
                reference.maximumSize = CGSize(width:352,height:198)
                reference.requestedTimeToleranceBefore = .zero
                reference.requestedTimeToleranceAfter = .zero
                let (expected,_) = try! await reference.image(at:CMTime(value:2200,timescale:1000))
                precondition(image.image!.tiffRepresentation == NSImage(cgImage:expected,size:.zero).tiffRepresentation)
                let displayed = image.image, x = image.frame.midX
                track.hover?(2200,163)
                precondition(!image.isHidden && image.image === displayed && image.frame.midX == x+3)
                track.select(3900)
                precondition(!track.viewport.contains(2200) && image.isHidden)
                track.zoom(0,at:0)
                precondition(track.notes.first?.text == "여기")
                let menu = picker.jumps(label("메모 ","Notes "))
                menu.performActionForItem(at:1)
                precondition(track.cursor == 1250)
                let caption = picker.picture.subviews.compactMap { $0 as? NSTextField }.first!
                await waitUntil { !caption.isHidden }
                precondition(!caption.isHidden && caption.stringValue == "여기")
                let soundMenu = picker.jumps(label("소리 ","Sound "))
                precondition(soundMenu !== menu && summary.soundMs?.first?.first == 0)
                track.start = 500
                track.end = 3200
                soundMenu.performActionForItem(at:1)
                precondition(track.cursor == 0 && track.start == 500 && track.end == 3200)
                precondition(picker.shows(label("현재 ","Position ")+"00:00.000"))
                precondition(picker.shows(label("선택 ","Selection ")+"00:00.500 – 00:03.200"+label(" (2.7초)"," (2.7s)")))
                track.start = 0
                track.end = track.duration
                panel.performClose(nil)
            }
            let closed = await picker.choose()
            await previewCheck.value
            precondition(closed == nil)
            let range = track.bounds.width-16
            @MainActor func mouse(_ type:NSEvent.EventType,_ fraction:CGFloat) -> NSEvent {
                let p = track.convert(CGPoint(x:8+range*fraction,y:40),to:nil)
                return NSEvent.mouseEvent(with:type,location:p,modifierFlags:[],timestamp:0,windowNumber:panel.windowNumber,context:nil,eventNumber:0,clickCount:1,pressure:1)!
            }
            track.mouseDown(with:mouse(.leftMouseDown,0))
            track.mouseDragged(with:mouse(.leftMouseDragged,0.2))
            track.mouseDown(with:mouse(.leftMouseDown,1))
            track.mouseDragged(with:mouse(.leftMouseDragged,0.7))
            let destination = ProcessInfo.processInfo.environment["SPKA_HOME"]!+"/excerpt.mp4"
            let result = picker.arguments(destination)
            precondition(result == ["video",selection.id,"1000","3500",destination])
            precondition(picker.type.numberOfItems == 4)
            picker.type.selectItem(at:3)
            picker.type.sendAction(picker.type.action,to:picker.type.target)
            precondition(picker.type.title == label("영상·소리·이벤트","Video + Sound + Events"))
            precondition(picker.arguments(destination).first == "clip")
            picker.type.selectItem(at:1)
            picker.type.sendAction(picker.type.action,to:picker.type.target)
            precondition(picker.shows(label("미리보기도 무음 · 이벤트 제외","Muted preview · No events")))
            picker.type.selectItem(at:0)
            picker.type.sendAction(picker.type.action,to:picker.type.target)
            precondition(picker.arguments(destination) == result)
            precondition(delegate.pasteboard.string(forType:.string) == nil)
            let saved = try! await delegate.save(picker.input,(result,destination,true))
            precondition(saved.path == destination && FileManager.default.fileExists(atPath:destination))
            let request = delegate.pasteboard.string(forType:.string)!
            precondition(request.contains(label("실제로 들리는 말","audible feedback")))
            precondition(request.hasSuffix("\n"+destination) && !request.contains(selection.id) && !request.contains(input.revision))
            let wav = destination+".wav"
            let sound = try! await delegate.save(picker.input,(["audio",selection.id,"100","500",wav],wav,true))
            let audioRequest = delegate.pasteboard.string(forType:.string)!
            precondition(sound.path == wav && audioRequest.hasSuffix("\n"+wav) && !audioRequest.contains("spka review"))
            let originalLog = URL(fileURLWithPath:summary.eventLog!)
            let savedLog = try! Data(contentsOf:originalLog)
            try! savedLog.write(to:originalLog,options:.atomic)
            let before = delegate.pasteboard.changeCount
            do {
                try await delegate.copyVerified(input)
                preconditionFailure("A replacement was copied from a stale menu")
            } catch is Failure {
                precondition(delegate.pasteboard.changeCount == before)
            } catch { preconditionFailure(error.localizedDescription) }
            do {
                _ = try await delegate.timeline(selection.id,expected:input)
                preconditionFailure("A replacement was opened from a stale menu")
            } catch is Failure {} catch { preconditionFailure(error.localizedDescription) }
            let fresh = try! await delegate.timeline(selection.id)!.reviewInput!
            precondition(fresh.id == input.id && fresh.revision != input.revision)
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
            let (stopped,stoppedIndex) = await find(label("원본 검토 요청 복사","Copy Original Review Request"))
            let stoppedInput = stopped.items[stoppedIndex].representedObject as! ReviewInput
            precondition(stoppedInput.id != input.id)
            await click(microphone)
            _ = await find(microphone,state:.off)
            print("Menu completed")
            exit(0)
        }
        withExtendedLifetime(delegate) { app.run() }
    }
}
