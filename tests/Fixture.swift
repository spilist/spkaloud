import AVFoundation
import AppKit
import ScreenCaptureKit

func expect(_ passed:Bool,_ message:String = "Check failed",file:StaticString = #fileID,line:UInt = #line) {
    if !passed { fatalError(message,file:file,line:line) }
}

@main struct Fixture {
    static func checkScope() {
        let a = Surface(pid:1,id:3,bounds:CGRect(x:20,y:20,width:80,height:100))
        let b = Surface(pid:2,id:4,bounds:a.bounds)
        let point = CGPoint(x:60,y:70)
        let window = ActivityScope(display:nil,app:1,window:3)
        let app = ActivityScope(display:CGRect(x:0,y:0,width:200,height:200),app:1,window:nil)
        let region = ActivityScope(display:a.bounds,app:nil,window:nil)
        func unexpectedLookup() -> [Surface] { fatalError("A display must not query window ownership") }
        expect(region.point(point,surfaces:unexpectedLookup(),front:0)?.1 == 5000)
        expect(region.point(.zero,surfaces:unexpectedLookup(),front:0) == nil)
        let other = Surface(pid:1,id:5,bounds:a.bounds)
        expect(window.point(point,surfaces:[a],front:1)?.0 == 5000)
        expect(window.point(point,surfaces:[b,a],front:1) == nil)
        expect(window.point(point,surfaces:[a],front:2) == nil)
        expect(!window.permitsCommands([a,other],front:1))
        expect(!app.permitsCommands([a,b],front:2))
        expect(app.permitsCommands([a,other],front:1))
        expect(!app.permitsCommands([],front:1))
        expect(!app.permitsCommands([Surface(pid:1,id:3,bounds:a.bounds.offsetBy(dx:180,dy:0))],front:1))
    }

    static func checkRegion() {
        func accepted(_ value:String) -> Bool { (try? Region.parse(value,width:200,height:100)) != nil }
        expect(accepted("0,0,16,16") && accepted("184,84,16,16") && accepted("0,0,200,100"))
        for value in ["0,0,15,16","0,0,16,15","185,84,16,16","184,85,16,16","-1,0,16,16","0,0,201,16",
                      "9223372036854775807,0,16,16","0,0,16","0,0,16,16,","0,0,16,16.5",""] {
            expect(!accepted(value),value)
        }
        let size = CGSize(width:200,height:100)
        expect(Region.validated(CGRect(x:184,y:84,width:16,height:16),in:size) != nil)
        for rect in [CGRect(x:184.5,y:0,width:16,height:16),CGRect(x:185,y:0,width:16,height:16),CGRect.null] {
            expect(Region.validated(rect,in:size) == nil)
        }
    }

    @MainActor static func annotate(cancel:Bool) {
        _ = NSApplication.shared
        let frame = CGContext(data:nil,width:640,height:360,bitsPerComponent:8,bytesPerRow:0,
            space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue)!.makeImage()!
        let jpeg = NSBitmapImageRep(cgImage:frame).representation(using:.jpeg,properties:[:])!
        let view = AnnotationView(frame,on:NSScreen.main!,ms:2000,history:[EarlierFrame(ms:1250,jpeg:jpeg)],status:"")
        var result:Annotation?
        var replies = 0
        view.show(present:{ _ in }) { result = $0; replies += 1 }
        if cancel {
            view.cancelOperation(nil)
            expect(result == nil && replies == 1)
            Annotation.emit(result)
            return
        }
        let arrows = view.subviews.compactMap { $0 as? NSButton }
        let left = arrows.first { $0.tag == -1 }!
        let right = arrows.first { $0.tag == 1 }!
        expect(left.isEnabled && !right.isEnabled)
        left.performClick(nil)
        expect(!left.isEnabled && right.isEnabled)
        let hint = view.subviews.compactMap { $0 as? NSTextField }.first { !$0.isHidden && !$0.isEditable }
        expect(hint?.stringValue.hasPrefix(label("0.8초 전","0.8s ago")) == true)
        func mouse(_ type:NSEvent.EventType,_ x:CGFloat,_ y:CGFloat,_ view:AnnotationView) -> NSEvent {
            let p = view.convert(CGPoint(x:x*view.bounds.width,y:y*view.bounds.height),to:nil)
            return NSEvent.mouseEvent(with:type,location:p,modifierFlags:[],timestamp:0,windowNumber:view.window!.windowNumber,context:nil,eventNumber:0,clickCount:1,pressure:1)!
        }
        view.mouseDown(with:mouse(.leftMouseDown,0.75,0.8,view))
        view.mouseDragged(with:mouse(.leftMouseDragged,0.3,0.4,view))
        view.mouseUp(with:mouse(.leftMouseUp,0.25,0.2,view))
        let field = view.subviews.compactMap { $0 as? NSTextField }.first { $0.isEditable }!
        expect(!field.isHidden && view.bounds.contains(field.frame))
        let editor = field.currentEditor() as! NSTextView
        editor.insertText("첫줄",replacementRange:NSRange(location:0,length:0))
        view.keyEvent = {
            NSEvent.keyEvent(with:.keyDown,location:.zero,modifierFlags:.shift,timestamp:0,windowNumber:0,
                context:nil,characters:"\r",charactersIgnoringModifiers:"\r",isARepeat:false,keyCode:36)!
        }
        expect(view.control(field,textView:editor,doCommandBy:#selector(NSResponder.insertNewline(_:))))
        expect(result == nil && replies == 0 && editor.string.contains("\n"))
        view.keyEvent = nil
        editor.string = ""
        editor.insertText("여기",replacementRange:NSRange(location:0,length:0))
        editor.doCommand(by:#selector(NSResponder.insertNewline(_:)))
        view.cancelOperation(nil)
        expect(result?.ms == 1250 && result?.markedMs == 2000)
        expect(result?.rect == [2500,2000,5000,6000] && replies == 1)
        let zoom = AnnotationView(frame,on:NSScreen.main!,ms:0,status:"",selecting:true)
        var area:[Int]?
        zoom.show(present:{ _ in }) { area=$0?.rect }
        zoom.mouseDown(with:mouse(.leftMouseDown,0.75,0.8,zoom))
        zoom.mouseUp(with:mouse(.leftMouseUp,0.25,0.2,zoom))
        expect(area == result?.rect)
        Annotation.emit(result)
    }

    static let owner = ProcessInfo.processInfo.environment["SPKA_TEST_OWNER"].flatMap(pid_t.init)
    static let ownerExit = owner.map { DispatchSource.makeProcessSource(identifier:$0,eventMask:.exit,queue:.global()) }

    @MainActor static func main() async throws {
        ownerExit?.setEventHandler { exit(1) }
        ownerExit?.activate()
        if let owner, kill(owner,0) != 0 { exit(1) }
        let args = CommandLine.arguments
        guard args.count == 6 && args[1] == "capture" else { return await Capture.run() }
        if args[4] == "--pick" {
            let target = Target(rawValue:args[5])!
            let env = ProcessInfo.processInfo.environment
            struct SyntheticInput: Error {}
            do {
                _ = try await target.resolve(pick:{ _ in
                    if env["CANCEL"] != nil { throw Cancelled() }
                    throw SyntheticInput()
                },drag:{
                    _ = NSApplication.shared
                    let area = try await Region.choose { panels in
                        let panel = panels.last!
                        let view = panel.contentView as! Region
                        if env["CANCEL"] != nil { return view.cancelOperation(nil) }
                        if env["DISPLAY_CHANGE"] != nil {
                            return NotificationCenter.default.post(name:NSApplication.didChangeScreenParametersNotification,object:nil)
                        }
                        func mouse(_ type:NSEvent.EventType,_ x:CGFloat,_ y:CGFloat) -> NSEvent {
                            NSEvent.mouseEvent(with:type,location:CGPoint(x:x,y:view.bounds.height-y),modifierFlags:[],timestamp:0,windowNumber:panel.windowNumber,context:nil,eventNumber:0,clickCount:1,pressure:1)!
                        }
                        view.mouseDown(with:mouse(.leftMouseDown,2,2))
                        view.mouseUp(with:mouse(.leftMouseUp,3,3))
                        view.mouseDown(with:mouse(.leftMouseDown,330,200))
                        view.mouseDragged(with:mouse(.leftMouseDragged,10,20))
                        view.mouseUp(with:mouse(.leftMouseUp,10,20))
                    }
                    let config = SCStreamConfiguration()
                    try Region.configure(config,rect:area.rect,size:area.frame.size)
                    expect(config.sourceRect == CGRect(x:10,y:20,width:320,height:180))
                    return area
                },lookup:{
                    throw NSError(domain:SCStreamErrorDomain,code:SCStreamError.Code.userDeclined.rawValue)
                })
                fatalError()
            } catch is SyntheticInput {} catch { captureExit(error) }
        }
        let cancel = ProcessInfo.processInfo.environment["CANCEL_START"] != nil
        let permit: StartPermit
        do {
            permit = try await StartPermit.request(interactive:true,newArea:cancel,newMic:false,prepare:{
                _ = NSApplication.shared
                let panel = StartBar.build(voice:true)
                expect(panel.frame.width > 120 && panel.frame.height > 30)
            },confirm:{ false })
        } catch { captureExit(error) }
        let url = URL(fileURLWithPath: CommandLine.arguments[2])
        let source = AVURLAsset(url: URL(fileURLWithPath: ProcessInfo.processInfo.environment["FIXTURE"]!))
        let reader = try AVAssetReader(asset: source)
        let track = try await source.loadTracks(withMediaType: .video)[0]
        let size = try await track.load(.naturalSize)
        let length = try await source.load(.duration)
        let v = AVAssetReaderTrackOutput(track: track,
            outputSettings: [kCVPixelBufferPixelFormatTypeKey as String:kCVPixelFormatType_32BGRA])
        let a = AVAssetReaderTrackOutput(track: try await source.loadTracks(withMediaType: .audio)[0],
            outputSettings: [AVFormatIDKey:kAudioFormatLinearPCM])
        reader.add(v)
        reader.add(a)
        try check(reader.startReading(),"Reader failed")
        let sink = try Recorder(url,Int(size.width),Int(size.height),CommandLine.arguments[3] == "mic",permit:permit)
        let clock = ContinuousClock()
        let begin = clock.now
        var announced = false
        let hold = ProcessInfo.processInfo.environment["ACTIONS"] != nil
        var video = v.copyNextSampleBuffer()
        while let audio = a.copyNextSampleBuffer() {
            try await clock.sleep(until:begin.advanced(by:.seconds(audio.presentationTimeStamp.seconds)))
            while let frame = video, frame.presentationTimeStamp <= audio.presentationTimeStamp {
                if hold && frame.presentationTimeStamp.seconds >= 1 { sink.resumeScreen = CMTime(value:2,timescale:1) }
                if frame.presentationTimeStamp.seconds < length.seconds - 2 { sink.ingest(frame,true) }
                video = v.copyNextSampleBuffer()
            }
            let count = sink.sound
            sink.ingest(audio,false)
            if hold && (1.1...2.0).contains(audio.presentationTimeStamp.seconds) {
                expect(sink.last!.presentationTimeStamp.seconds < 1 && sink.sound == count+1)
            }
            if announced && ProcessInfo.processInfo.environment["SPKA_METER"] == "1" {
                sink.meter.report(audio.presentationTimeStamp.seconds)
            }
            if let error = sink.error { throw error }
            if !announced && tracksReady(video:sink.last != nil,mic:sink.mic != nil,audio:sink.sound > 0) {
                announced = true
                print("ready",Int(host().seconds * 1000),"commands")
                if ProcessInfo.processInfo.environment["ACTIONS"] != nil {
                    checkScope()
                    checkRegion()
                    print("move 2000 1000")
                    print("typing")
                    print("command undo")
                    print("typing secret")
                    print("command other")
                    PointerStats(received:5,throttled:3,outside:1).report()
                }
                fflush(stdout)
            }
        }
        if ProcessInfo.processInfo.environment["SYSTEM_STOP"] == nil {
            while let command = readLine() {
                if let gate = ProcessInfo.processInfo.environment["NOTE_GATE"] {
                    while !FileManager.default.fileExists(atPath:gate) { usleep(20_000) }
                }
                if command == "annotate" { annotate(cancel:ProcessInfo.processInfo.environment["CANCEL_NOTE"] != nil) }
            }
        }
        if ProcessInfo.processInfo.environment["FAIL"] != nil { exit(1) }
        try await sink.finish(length)
    }
}
