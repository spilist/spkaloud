import AVFoundation
import Foundation
import ScreenCaptureKit

@main struct Fixture {
    static func checkScope() {
        let a = Surface(pid:1,id:3,bounds:CGRect(x:20,y:20,width:80,height:100))
        let b = Surface(pid:2,id:4,bounds:a.bounds)
        let point = CGPoint(x:60,y:70)
        let window = ActivityScope(display:nil,app:1,window:3)
        let app = ActivityScope(display:CGRect(x:0,y:0,width:200,height:200),app:1,window:nil)
        let other = Surface(pid:1,id:5,bounds:a.bounds)
        precondition(window.point(point,surfaces:[a],front:1)?.0 == 5000)
        precondition(window.point(point,surfaces:[b,a],front:1) == nil)
        precondition(window.point(point,surfaces:[a],front:2) == nil)
        precondition(!window.permitsCommands([a,other],front:1))
        precondition(!app.permitsCommands([a,b],front:2))
        precondition(app.permitsCommands([a,other],front:1))
        precondition(!app.permitsCommands([],front:1))
        precondition(!app.permitsCommands([Surface(pid:1,id:3,bounds:a.bounds.offsetBy(dx:180,dy:0))],front:1))
    }

    @MainActor static func main() async throws {
        if CommandLine.arguments[1] == "actions" {
            try InteractionSettings.command(CommandLine.arguments[2])
            return
        }
        checkScope()
        let args = CommandLine.arguments
        if args[4] == "--pick" {
            let env = ProcessInfo.processInfo.environment
            let denial = SCStreamError.Code.userDeclined.rawValue
            precondition(CaptureIssue.classify(NSError(domain:"other",code:denial)) == nil)
            let edge = try Region.parse("4,4,16,16",width:20,height:20)
            let config = SCStreamConfiguration()
            let size = CGSize(width:20,height:20)
            for invalid in [nil, edge.offsetBy(dx:1,dy:0), edge.offsetBy(dx:-5,dy:0)] {
                do {
                    try Region.configure(config,rect:invalid,size:size)
                    preconditionFailure()
                } catch CaptureIssue.display {}
            }
            try Region.configure(config,rect:edge,size:size)
            precondition(config.sourceRect == edge)
            precondition((try? Region.parse("0,0,\(Int.max),16",width:20,height:20)) == nil)
            do {
                _ = try await Selection.resolve(args[4],args[5],pick:{ target in
                    precondition(target.rawValue == args[5])
                    if env["DENY"] != nil || (env["MENU_CASES"] != nil && target == .region) {
                        precondition(target.mode == .singleDisplay)
                        throw NSError(domain:SCStreamErrorDomain,code:denial)
                    }
                    throw Cancelled()
                },lookup:{ preconditionFailure("Picker must not enumerate screens") })
                preconditionFailure()
            } catch is Cancelled {
                if env["CANCEL"] != nil || (env["MENU_CASES"] != nil && args[5] != "app") { captureExit(Cancelled()) }
            } catch { captureExit(error) }
        }
        let url = URL(fileURLWithPath: CommandLine.arguments[2])
        let source = AVURLAsset(url: URL(fileURLWithPath: ProcessInfo.processInfo.environment["FIXTURE"]!))
        let reader = try AVAssetReader(asset: source)
        let v = AVAssetReaderTrackOutput(track: try await source.loadTracks(withMediaType: .video)[0],
            outputSettings: [kCVPixelBufferPixelFormatTypeKey as String:kCVPixelFormatType_32BGRA])
        let a = AVAssetReaderTrackOutput(track: try await source.loadTracks(withMediaType: .audio)[0],
            outputSettings: [AVFormatIDKey:kAudioFormatLinearPCM])
        reader.add(v)
        reader.add(a)
        try check(reader.startReading(),"Reader failed")
        let sink = try Recorder(url,640,360,CommandLine.arguments[3] == "mic")
        print("ready",Int(host().seconds * 1000),"commands")
        if ProcessInfo.processInfo.environment["ACTIONS"] != nil {
            print("move 2000 1000")
            print("typing")
            print("command undo")
            print("typing secret")
            print("command other")
        }
        fflush(stdout)
        var video = v.copyNextSampleBuffer()
        while let audio = a.copyNextSampleBuffer() {
            while let frame = video, frame.presentationTimeStamp <= audio.presentationTimeStamp {
                if frame.presentationTimeStamp.seconds < 3 { sink.ingest(frame,true) }
                video = v.copyNextSampleBuffer()
            }
            sink.ingest(audio,false)
            if let error = sink.error { throw error }
            try await Task.sleep(for:.milliseconds(8))
        }
        if ProcessInfo.processInfo.environment["SYSTEM_STOP"] == nil { _ = readLine() }
        if ProcessInfo.processInfo.environment["FAIL"] != nil { exit(1) }
        try await sink.finish(CMTime(seconds:5,preferredTimescale:600))
    }
}
