import AppKit

extension RangePicker {
    var buttons:[NSButton] {
        panel.contentView!.subviews.compactMap { $0 as? NSStackView }
            .flatMap { $0.arrangedSubviews }.compactMap { $0 as? NSButton }
    }

    func button(_ selector:String) -> NSButton {
        buttons.first { $0.action == NSSelectorFromString(selector) }!
    }

    func jumps(_ title:String) -> NSMenu {
        let menu = buttons.compactMap { $0 as? NSPopUpButton }
            .first { $0.pullsDown && $0.item(at:0)?.title.hasPrefix(title) == true }!.menu!
        menu.delegate?.menuNeedsUpdate?(menu)
        return menu
    }
}

extension MenuFlow {
    static func waitForPlayback(_ condition:()->Bool) async {
        for _ in 0..<200 {
            if condition() { return }
            try? await Task.sleep(for:.milliseconds(20))
        }
        preconditionFailure("Playback timed out")
    }

    static func checkPlayback(_ menu:Menu) async throws {
        let folder = ProcessInfo.processInfo.environment["SPKA_HOME"]!+"/player"
        let summary = try await menu.timeline(folder)!
        let picker = RangePicker(summary)!
        let track = picker.track
        let actions = Task { @MainActor in
            @MainActor func output(_ index:Int) {
                picker.type.selectItem(at:index)
                picker.type.sendAction(picker.type.action,to:picker.type.target)
            }
            await waitForPlayback { picker.panel.isVisible }
            let remaining = picker.button("playRemaining")
            let title = label("소리 ","Sound ")
            precondition(track.sound.ranges == [0..<1020,1400..<2000,3000..<5000])
            track.select(500,-1)
            track.select(4500,1)
            picker.jumps(label("녹음 누락 ","Recording gaps ")).performActionForItem(at:1)
            precondition(track.cursor == 1020 && track.sound.gap(at:track.cursor) == 1020..<1400)
            track.zoom(2,at:8)
            picker.button("all").performClick(nil)
            precondition(track.cursor == 1020 && track.selection == 0..<track.duration && track.viewport == track.selection)
            track.select(500,-1)
            track.select(4500,1)
            let sounds = picker.jumps(title)
            precondition(sounds.items[1].title.hasSuffix(label("미재생","Unplayed")))
            sounds.performActionForItem(at:1)
            precondition(track.cursor == 0 && track.selection == 500..<4500)
            precondition(track.sound.remaining(in:track.selection) == 2620)

            track.select(3300)
            picker.toggle()
            track.select(3200)
            picker.toggle()
            track.select(3400)
            output(1)
            precondition(!remaining.isEnabled)
            picker.toggle()
            await waitForPlayback { track.cursor >= 3650 }
            picker.toggle()
            precondition(track.sound.played.isEmpty)
            output(0)
            remaining.performClick(nil)
            precondition(track.cursor == 500)
            await waitForPlayback { track.cursor >= 720 }
            picker.toggle()
            let next = track.cursor
            precondition(track.sound.next(in:track.selection) == next)
            precondition(picker.jumps(title).items[1].title.hasSuffix(label("일부 재생","Partly played")))
            track.select(3500)
            remaining.performClick(nil)
            precondition(track.cursor == next)
            await waitForPlayback { track.cursor >= 2100 }
            picker.toggle()
            precondition(track.sound.next(in:track.selection) == 3000)
            precondition(!track.sound.played.intersects(integersIn:1020..<1400))
            precondition(picker.jumps(title).items[2].title.hasSuffix(label("재생됨","Played")))

            track.select(3000,-1)
            track.select(3700,1)
            remaining.performClick(nil)
            await waitForPlayback { !remaining.isEnabled }
            precondition(track.sound.next(in:track.selection) == nil && track.sound.remaining(in:track.selection) == 0)
            track.zoom(100,at:8)
            track.select(3500)
            precondition(track.viewport.contains(3500) && track.span < track.duration)
            output(1)
            picker.panel.performClose(nil)
        }
        let closed = await picker.choose()
        await actions.value
        precondition(closed == nil)
        let position = picker.position
        let reopened = RangePicker(try await menu.timeline(folder)!,resume:position)!
        precondition(reopened.arguments("out") == ["silent",folder,"3000","3700","out"])
        precondition(reopened.track.cursor == position.cursor && reopened.track.sound.played == position.played)
        precondition(reopened.track.viewport == position.viewport && !reopened.button("playRemaining").isEnabled)
        reopened.panel.close()
        let focus:[String:Any] = ["id":folder,"inputRevision":position.input.revision,"video":summary.video!,
                                  "durationMs":181000,"microphone":true,"focusMs":2100]
        let explicit = try JSONDecoder().decode(Response.self,from:JSONSerialization.data(withJSONObject:focus))
        let focused = RangePicker(explicit,resume:position)!
        precondition(focused.track.cursor == 2100 && focused.track.selection == 0..<181000)
        focused.panel.close()
        try FileManager.default.setAttributes([.modificationDate:Date(timeIntervalSince1970:1)],ofItemAtPath:summary.video!)
        let before = menu.pasteboard.changeCount
        let destination = folder+"/stale.mp4"
        do {
            _ = try await menu.save(picker.input,(picker.arguments(destination),destination,true))
            preconditionFailure("A different recording was accepted")
        } catch is Failure {
            precondition(menu.pasteboard.changeCount == before && !FileManager.default.fileExists(atPath:destination))
        }
        let changed = RangePicker(try await menu.timeline(folder)!,resume:position)!
        precondition(changed.track.cursor == 0 && changed.track.sound.played.isEmpty)
        precondition(changed.track.selection == 0..<181000)
        changed.panel.close()
        for (name,canPlay) in [("noaudio.mp4",true),("missing.mp4",false)] {
            let synthetic:[String:Any] = ["id":name,"inputRevision":"synthetic","video":folder+"/"+name,"durationMs":181000,
                                          "microphone":true,"soundMs":[[0,1000]]]
            let input = try JSONDecoder().decode(Response.self,from:JSONSerialization.data(withJSONObject:synthetic))
            let failed = RangePicker(input)!
            let check = Task { @MainActor in
                await waitForPlayback { failed.panel.isVisible && !failed.button("playRemaining").isEnabled }
                precondition(failed.button("toggle").isEnabled == canPlay)
                precondition(failed.track.sound.played.isEmpty)
                failed.panel.performClose(nil)
            }
            _ = await failed.choose()
            await check.value
        }
        print("Playback, gaps and resume verified")
    }
}
