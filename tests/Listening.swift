import AppKit
import AVFoundation

extension RangePicker {
    var controls:[NSView] {
        panel.contentView!.subviews.compactMap { $0 as? NSStackView }
            .flatMap { $0.arrangedSubviews }
    }

    func shows(_ text:String) -> Bool {
        controls.compactMap { $0 as? NSTextField }.contains { !$0.isHidden && $0.stringValue == text }
    }

    func button(_ selector:String) -> NSButton {
        controls.compactMap { $0 as? NSButton }.first { $0.action == NSSelectorFromString(selector) }!
    }

    func jumps(_ title:String) -> NSMenu {
        let menu = controls.compactMap { $0 as? NSPopUpButton }
            .first { $0.pullsDown && $0.item(at:0)?.title.hasPrefix(title) == true }!.menu!
        menu.delegate?.menuNeedsUpdate?(menu)
        return menu
    }
}

extension MenuFlow {
    static func waitUntil(line:UInt = #line,timeout:Duration = .seconds(60),_ condition:()->Bool) async {
        let deadline = ContinuousClock.now + timeout
        while ContinuousClock.now < deadline {
            if condition() { return }
            try? await Task.sleep(for:.milliseconds(20))
        }
        preconditionFailure("Timed out",line:line)
    }

    static func checkPlayerDelays(_ summary:Response,_ movie:String) async {
        let pending = Track(summary,summary.durationMs!,nil)
        let interrupted = Track(summary,summary.durationMs!,nil)
        let waiting = Playback(movie,pending,expectsAudio:false)
        let stopped = Playback(movie,interrupted,expectsAudio:false)
        defer { waiting.close(); stopped.close() }
        for playback in [waiting,stopped] {
            playback.preview(silent:true)
            playback.observe()
        }
        let player = waiting.layer.player!
        let item = player.currentItem!
        player.replaceCurrentItem(with:nil)
        waiting.play()
        stopped.play()
        await waitUntil(timeout:.seconds(8)) { interrupted.cursor > 0 }
        stopped.layer.player!.pause()
        await waitUntil(timeout:.seconds(8)) { waiting.delay != nil && stopped.delay != nil }
        precondition(waiting.delay == .preparing && waiting.playing && pending.cursor == 0)
        precondition(stopped.delay == .stalled && !stopped.playing)
        let position = interrupted.cursor
        player.replaceCurrentItem(with:item)
        stopped.play()
        await waitUntil(timeout:.seconds(8)) { pending.cursor > 0 && interrupted.cursor > position }
        precondition(waiting.delay == nil && stopped.delay == nil)
        precondition(pending.sound.played.isEmpty && interrupted.sound.played.isEmpty)
    }

    static func checkPlayedStrip() throws {
        let data = Data(#"{"microphone":true,"soundMs":[[0,500]]}"#.utf8)
        let track = Track(try JSONDecoder().decode(Response.self,from:data),500,nil)
        track.setFrameSize(NSSize(width:776,height:52))
        track.sound.record(0..<250)
        let strip = NSBitmapImageRep(bitmapDataPlanes:nil,pixelsWide:776,pixelsHigh:52,bitsPerSample:8,
            samplesPerPixel:4,hasAlpha:true,isPlanar:false,colorSpaceName:.deviceRGB,bytesPerRow:0,bitsPerPixel:0)!
        NSGraphicsContext.saveGraphicsState()
        defer { NSGraphicsContext.restoreGraphicsState() }
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep:strip)!
        NSColor.clear.setFill()
        track.bounds.fill(using:.copy)
        track.draw(track.bounds)
        for x in 14..<762 {
            precondition((strip.colorAt(x:x,y:29)!.alphaComponent > 0.5) == (x < 388))
        }
    }

    static func checkTrim(_ picker:RangePicker) {
        let track = picker.track
        let middle = track.duration/2
        track.select(middle,-1)
        let initial = picker.arguments("test.mp4")
        func pointer(_ type:NSEvent.EventType,_ x:CGFloat) -> NSEvent {
            let p = track.convert(NSPoint(x:x,y:35),to:nil)
            return NSEvent.mouseEvent(with:type,location:p,modifierFlags:[],timestamp:0,
                windowNumber:picker.panel.windowNumber,context:nil,eventNumber:0,clickCount:1,pressure:1)!
        }
        let x = track.bounds.midX-3
        track.mouseDown(with:pointer(.leftMouseDown,x))
        precondition(picker.arguments("test.mp4") == initial && track.cursor == middle)
        track.mouseDragged(with:pointer(.leftMouseDragged,x+1))
        precondition(track.start == middle+Int((CGFloat(track.duration)/(track.bounds.width-16)).rounded()))
        track.mouseDragged(with:pointer(.leftMouseDragged,x))
        track.mouseUp(with:pointer(.leftMouseUp,x))
        precondition(picker.arguments("test.mp4") == initial)
    }

    static func checkRangeLayout(_ movie:String) throws {
        let fixture:[String:Any] = [
            "id":"layout","inputRevision":"test","video":movie,"eventLog":"events",
            "durationMs":28_803_257,"microphone":true,"soundMs":[[0,500],[1000,1800]],
            "notes":["micGap"],"ticks":[["ms":100,"kind":"annotation"]]
        ]
        let data = try JSONSerialization.data(withJSONObject:fixture)
        let summary = try JSONDecoder().decode(Response.self,from:data)
        for width in [600,720,800] {
            let picker = RangePicker(summary,screen:CGSize(width:width+48,height:768))!
            defer { picker.panel.close() }
            picker.track.cursor = picker.track.duration-1
            picker.track.sound.limit(to:IndexSet(integersIn:500..<picker.track.duration))
            picker.type.selectItem(at:3)
            picker.type.sendAction(picker.type.action,to:picker.type.target)
            let view = picker.panel.contentView!
            view.layoutSubtreeIfNeeded()
            precondition(picker.shows(label("일부 소리 재생 불가","Some audio unavailable")))
            for row in view.subviews.compactMap({ $0 as? NSStackView }) {
                precondition(row.detachedViews.isEmpty)
                for control in row.arrangedSubviews where control is NSControl && !control.isHidden {
                    let rect = control.alignmentRect(forFrame:control.frame)
                    precondition(rect.minX >= -1 && rect.maxX <= row.bounds.width+1)
                    precondition(rect.width+1 >= control.intrinsicContentSize.width)
                }
            }
            checkTrim(picker)
        }
    }

    static func checkOverlappingNotes(_ video:String) async throws {
        let brief = "When I change the playback speed, keep the selected range in view and make sure the remaining time updates too."
        let ticks:[[String:Any]] = [
            ["kind":"annotation","ms":1000,"markedMs":3200,"untilMs":4600,"text":"long","rect":[0,0,0.5,0.5]],
            ["kind":"annotation","ms":2000,"markedMs":2000,"untilMs":2100,"text":brief,"rect":[0,0,0.5,0.5]],
            ["kind":"annotation","ms":2000,"text":"point","rect":[0,0,0.5,0.5]]
        ]
        let input:[String:Any] = ["id":"notes","inputRevision":"test","video":video,"durationMs":5000,"ticks":ticks]
        let summary = try JSONDecoder().decode(Response.self,from:JSONSerialization.data(withJSONObject:input))
        let picker = RangePicker(summary,screen:CGSize(width:648,height:720))!
        let caption = picker.picture.subviews.compactMap { $0 as? NSTextField }.first!
        let track = picker.track
        track.select(2000)
        await waitUntil { !caption.isHidden }
        precondition(caption.stringValue == "point")
        let single = caption.frame.height
        picker.jumps(label("메모 ","Notes ")).performActionForItem(at:2)
        precondition(!caption.isHidden && caption.stringValue == brief && caption.toolTip == brief)
        precondition(caption.frame.height > single && picker.picture.bounds.contains(caption.frame))
        track.select(2099)
        precondition(!caption.isHidden && caption.stringValue == brief)
        track.select(2100)
        precondition(!caption.isHidden && caption.stringValue == "↶ 00:01.000   long")
        track.select(1000)
        precondition(!caption.isHidden && caption.stringValue == "long")
        track.select(4600)
        precondition(caption.isHidden)
        track.select(2000)
        precondition(!caption.isHidden && caption.stringValue == "point")
        picker.panel.close()
    }

    static func checkPlayback(_ menu:Menu) async throws {
        try checkPlayedStrip()
        let folder = ProcessInfo.processInfo.environment["SPKA_HOME"]!+"/player"
        try checkRangeLayout(folder+"/recording.mp4")
        try await checkOverlappingNotes(folder+"/recording.mp4")
        let summary = try await menu.timeline(folder)!
        async let delays:Void = checkPlayerDelays(summary,folder+"/noaudio.mp4")
        let picker = RangePicker(summary)!
        let track = picker.track
        let actions = Task { @MainActor in
            @MainActor func output(_ index:Int) {
                picker.type.selectItem(at:index)
                picker.type.sendAction(picker.type.action,to:picker.type.target)
            }
            await waitUntil { picker.panel.isVisible }
            precondition(!NSApp.isActive && !picker.panel.isKeyWindow && picker.panel.alphaValue == 0)
            precondition(!menu.item.isVisible)
            let player = (picker.picture.layer as! AVPlayerLayer).player!
            precondition(player.volume > 0 && player.volume < 0.001)
            @MainActor func activeAudio() -> Bool {
                player.currentItem?.tracks.contains { $0.assetTrack?.mediaType == .audio && $0.isEnabled } == true
            }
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
            precondition(sounds.items[0].title == label("소리 구간 3개","Sound (3)"))
            precondition(sounds.items[1].title.hasSuffix(label("재생 전","Unplayed")))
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
            precondition(picker.shows(label("미리보기도 무음","Muted preview")))
            precondition(player.isMuted)
            precondition(picker.arguments("silent.mp4").first == "silent")
            picker.toggle()
            await waitUntil { track.cursor >= 3650 }
            precondition(!activeAudio() && track.sound.played.isEmpty)
            output(0)
            precondition(activeAudio() && !player.isMuted)
            precondition(picker.button("toggle").title == label("반복 재생","Loop") && player.rate == 0)
            remaining.performClick(nil)
            precondition(track.cursor == 500)
            await waitUntil {
                !track.sound.played.isEmpty || picker.shows(label("소리 출력을 확인하세요","Check audio output"))
                    || picker.shows(label("재생이 멈췄습니다","Playback stalled"))
            }
            if track.sound.played.isEmpty {
                precondition(track.cursor == 500 && track.selection == 500..<4500)
                output(1)
                picker.toggle()
                await waitUntil { track.cursor >= 750 }
                precondition(track.sound.played.isEmpty && !remaining.isEnabled)
                output(0)
                precondition(picker.button("toggle").title == label("반복 재생","Loop") && player.rate == 0)
                picker.panel.performClose(nil)
                return
            }
            picker.toggle()
            track.select(2100,1)
            let next = track.sound.next(in:track.selection)!
            precondition(!track.sound.played.contains(next))
            precondition(picker.jumps(title).items[1].title.hasSuffix(label("일부만 재생","Partly played")))
            track.select(3500)
            remaining.performClick(nil)
            precondition(track.cursor == next)
            await waitUntil { !remaining.isEnabled }
            picker.toggle()
            track.select(4500,1)
            precondition(track.sound.next(in:track.selection) == 3000)
            precondition(!track.sound.played.intersects(integersIn:1020..<1400))
            precondition(picker.jumps(title).items[2].title.hasSuffix(label("재생됨","Played")))

            track.select(3000,-1)
            track.select(3700,1)
            remaining.performClick(nil)
            await waitUntil { !remaining.isEnabled }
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
        if position.played.isEmpty {
            FileHandle.standardError.write(Data("Silent preview recovered. Audio clock did not advance. Check the output device and repeat the listening check.\n".utf8))
            exit(6)
        }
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
        try await checkScreenOnly(menu,folder)
        try await checkAudioAvailability(folder)
        await delays
        print("Playback, gaps and resume verified")
    }

    static func checkScreenOnly(_ menu:Menu,_ folder:String) async throws {
        let manifest = URL(fileURLWithPath:folder).appendingPathComponent("manifest.json")
        var fields = try JSONSerialization.jsonObject(with:Data(contentsOf:manifest)) as! [String:Any]
        fields["microphone"] = false
        try JSONSerialization.data(withJSONObject:fields).write(to:manifest)
        let screenOnly = RangePicker(try await menu.timeline(folder)!)!
        precondition((screenOnly.picture.layer as? AVPlayerLayer)?.player?.isMuted == true)
        precondition(screenOnly.type.numberOfItems == 1 && screenOnly.track.sound.ranges.isEmpty)
        let movie = folder+"/screen-only.mp4"
        screenOnly.track.select(500,1)
        let saved = try await menu.save(screenOnly.input,(screenOnly.arguments(movie),movie,true))
        let request = menu.pasteboard.string(forType:.string)!
        precondition(saved.path == movie && request.contains(label("화면 변화","visible changes on screen")))
        precondition(!request.contains(label("실제로 들리는 말","audible feedback")))
        screenOnly.panel.close()
    }

    static func checkAudioAvailability(_ folder:String) async throws {
        func syntheticPicker(_ name:String) throws -> RangePicker {
            let synthetic:[String:Any] = ["id":name,"inputRevision":"synthetic","video":folder+"/"+name,"durationMs":1000,
                                          "microphone":true,"soundMs":[[0,1000]]]
            let input = try JSONDecoder().decode(Response.self,from:JSONSerialization.data(withJSONObject:synthetic))
            return RangePicker(input)!
        }
        let partial = try syntheticPicker("partial.mov")
        let listen = Task { @MainActor in
            let remaining = partial.button("playRemaining")
            let warning = label("일부 소리 재생 불가","Some audio unavailable")
            await waitUntil { partial.panel.isVisible && remaining.isEnabled && partial.shows(warning) }
            let t = partial.track
            precondition(t.sound.remaining(in:t.selection) == 500)
            let cues = label("소리 ","Sound ")
            let available = partial.jumps(cues).items[1]
            precondition(available.title.hasSuffix(label("재생 전","Unplayed")+"  ·  "+warning))
            remaining.performClick(nil)
            precondition(t.cursor == 250 && t.selection == 0..<1000)
            await waitUntil { t.cursor > 800 && !remaining.isEnabled }
            precondition(t.sound.played == IndexSet(integersIn:250..<750))
            precondition(t.sound.timelineState(in:t.selection) == .partial)
            let finished = partial.jumps(cues).items[1]
            precondition(finished === available)
            precondition(finished.title.hasSuffix(label("재생 가능한 소리 모두 재생됨","All available audio played")+"  ·  "+warning))
            t.select(250,1)
            precondition(partial.shows(label("소리 재생 불가","Audio unavailable")))
            t.select(750,1)
            t.select(250,-1)
            precondition(!partial.shows(warning) && t.sound.timelineState(in:t.selection) == .played)
            partial.panel.performClose(nil)
        }
        _ = await partial.choose()
        await listen.value
        for (name,canPlay) in [("noaudio.mp4",true),("missing.mp4",false)] {
            let failed = try syntheticPicker(name)
            let check = Task { @MainActor in
                let warning = canPlay ? label("소리 재생 불가","Audio unavailable") : label("재생할 수 없음","Playback failed")
                await waitUntil { failed.panel.isVisible && failed.shows(warning) }
                precondition(!failed.button("playRemaining").isEnabled)
                precondition(failed.button("toggle").isEnabled == canPlay)
                let sound = failed.track.sound
                precondition(sound.played.isEmpty && sound.unavailable == IndexSet(integersIn:0..<1000))
                precondition(sound.remaining(in:failed.track.selection) == 0)
                let row = failed.jumps(label("소리 ","Sound ")).items[1]
                precondition(row.title == "00:00.000 – 00:01.000  ·  "+label("소리 재생 불가","Audio unavailable"))
                failed.panel.performClose(nil)
            }
            _ = await failed.choose()
            await check.value
        }
    }
}
