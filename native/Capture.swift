import Foundation
import ScreenCaptureKit
import AVFoundation
import AppKit


func check(_ ok: Bool, _ message: String) throws {
    if !ok { throw Failure(message) }
}

func writeFrame(_ image:CGImage,_ path:String) throws {
    guard let data = NSBitmapImageRep(cgImage:image).representation(using:.png,properties:[:]) else { throw Failure("Cannot encode frame") }
    try data.write(to:URL(fileURLWithPath:path),options:.withoutOverwriting)
}

func host() -> CMTime { CMClockGetTime(CMClockGetHostTimeClock()) }

final class Recorder: NSObject, SCStreamOutput, SCStreamDelegate {
    let queue = DispatchQueue(label: "spka.samples")
    let writer: AVAssetWriter
    let video: AVAssetWriterInput
    let mic: AVAssetWriterInput?
    var resumeScreen = CMTime.negativeInfinity
    var first: CMTime?
    var last: CMSampleBuffer?
    var visual = Visual()
    let history = FrameHistory()
    var meter = Meter()
    var sound = 0
    var dropped = 0
    var error: Error?
    var userStopped = false

    init(_ url: URL, _ width: Int, _ height: Int, _ voice: Bool, permit:StartPermit) throws {
        writer = try AVAssetWriter(outputURL: url, fileType: .mp4)
        video = AVAssetWriterInput(mediaType: .video, outputSettings: [
            AVVideoCodecKey: AVVideoCodecType.hevc,
            AVVideoWidthKey: width, AVVideoHeightKey: height,
            AVVideoCompressionPropertiesKey: [
                AVVideoAverageBitRateKey: 900000,
                AVVideoExpectedSourceFrameRateKey: 10,
                AVVideoMaxKeyFrameIntervalDurationKey: 4,
                AVVideoAllowFrameReorderingKey: false
            ]
        ])
        mic = voice ? AVAssetWriterInput(mediaType: .audio, outputSettings: [
            AVFormatIDKey: kAudioFormatMPEG4AAC, AVSampleRateKey: 48000,
            AVNumberOfChannelsKey: 1, AVEncoderBitRateKey: 48000
        ]) : nil
        super.init()
        for input in [video, mic].compactMap({$0}) {
            input.expectsMediaDataInRealTime = true
            try check(writer.canAdd(input), "Encoder unavailable")
            writer.add(input)
        }
        writer.movieFragmentInterval = CMTime(seconds: 4, preferredTimescale: 600)
        try check(writer.startWriting(), writer.error?.localizedDescription ?? "Cannot start encoder")
    }

    func stream(_ stream: SCStream, didStopWithError error: Error) {
        queue.async {
            let reason = error as NSError
            if reason.domain == SCStreamErrorDomain && reason.code == SCStreamError.Code.userStopped.rawValue {
                self.userStopped = true
            } else {
                self.error = error
            }
        }
    }

    func stream(_ stream: SCStream, didOutputSampleBuffer sample: CMSampleBuffer, of type: SCStreamOutputType) {
        if type == .screen {
            guard let info = CMSampleBufferGetSampleAttachmentsArray(sample, createIfNecessary: false) as? [[SCStreamFrameInfo:Any]],
                  info.first?[.status] as? Int == SCFrameStatus.complete.rawValue else { return }
        }
        ingest(sample, type == .screen)
    }

    func ingest(_ sample: CMSampleBuffer, _ screen: Bool) {
        guard error == nil, sample.isValid, sample.dataReadiness == .ready else { return }
        let time = sample.presentationTimeStamp
        guard admitSample(screen:screen,fresh:time > resumeScreen) else { return }
        if first == nil {
            guard screen else { return }
            writer.startSession(atSourceTime: time)
            first = time
        }
        guard time >= first!, let input = screen ? video : mic else { return }
        guard input.isReadyForMoreMediaData else {
            if screen { dropped += 1 } else { error = Failure("Microphone encoder fell behind") }
            return
        }
        guard input.append(sample) else {
            error = writer.error ?? Failure("Could not write sample")
            return
        }
        if screen {
            let count = visual.changes.count
            visual.sample(sample,since:first!)
            if visual.changes.count > count, let last {
                history.remember(last,before:visual.changes[count][0],since:first!)
            }
            last = sample
        } else { sound += 1; meter.add(sample,since:first!) }
    }

    func finish(_ end: CMTime) async throws {
        if let error { throw error }
        guard let first, let last, end > first else { throw Failure("No complete frames") }
        try check(mic == nil || sound > 0, "No microphone samples")
        let final = end - CMTime(value: 1, timescale: 600)
        if final > last.presentationTimeStamp {
            var timing = CMSampleTimingInfo(duration: end-final,presentationTimeStamp: final,decodeTimeStamp: .invalid)
            var copy: CMSampleBuffer?
            let status = CMSampleBufferCreateCopyWithNewTiming(allocator: nil,sampleBuffer: last,sampleTimingEntryCount: 1,sampleTimingArray: &timing,sampleBufferOut: &copy)
            try check(status == 0 && copy != nil && video.append(copy!), "Cannot extend final frame")
        }
        writer.endSession(atSourceTime: end)
        video.markAsFinished()
        mic?.markAsFinished()
        await writer.finishWriting()
        try check(writer.status == .completed, writer.error?.localizedDescription ?? "Incomplete recording")
        print("changes",String(decoding:try JSONEncoder().encode(visual.changes),as:UTF8.self))
        print("done",Int((end-first).seconds*1000),dropped,try meter.summary((end-first).seconds))
    }
}

#if !FIXTURE
@main
#endif
struct Capture {
    #if !FIXTURE
    @MainActor static func main() {
        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)
        Task { await run(); exit(0) }
        app.run()
    }

    #endif

    @MainActor static func run() async {
        do {
            let args = Array(CommandLine.arguments.dropFirst())
            switch args.first {
            case "actions" where args.count == 2:
                try InteractionSettings.command(args[1])
            #if !FIXTURE
            case "capture" where args.count == 5 && ["mic","silent"].contains(args[2]): try await capture(URL(fileURLWithPath: args[1]),args[2] == "mic", args[3], args[4])
            #endif
            case "levels" where args.count == 3:
                guard let interval = Int(args[2]), interval >= 50 else { throw Failure("Invalid peak interval") }
                try await Media(args[1]).levels(interval)
            #if !FIXTURE
            case "transcribe-audio" where args.count == 5:
                guard let from = Int64(args[2]), let to = Int64(args[3]), from >= 0, to > from else { throw Failure("Invalid time range") }
                let coverage = try await Media(args[1]).transcribeAudio(from,to,args[4])
                FileHandle.standardOutput.write(try JSONEncoder().encode(coverage))
            #endif
            case "probe" where args.count == 2: try await Media(args[1]).probe()
            case "scan" where args.count == 4:
                guard let start = Int64(args[2]), let end = Int64(args[3]) else { throw Failure("Invalid scan") }
                try await Media(args[1]).scan(start,end)
            case "select" where args.count == 3:
                guard let ms = Int(args[2]), ms >= 0 else { throw Failure("Invalid frame time") }
                try await Media(args[1]).select(ms)
            case "frame" where args.count >= 4: try await frames(args)
            case "review" where args.count == 2: try await Media(args[1]).review()
            case "audio", "video", "silent":
                guard args.count == 5, let lo = Int64(args[2]), let hi = Int64(args[3]) else { throw Failure("Invalid interval") }
                try await Media(args[1]).export(args[0],lo,hi,URL(fileURLWithPath:args[4]))
            default: throw Failure("Use spka")
            }
        } catch { captureExit(error) }
    }

    static func frames(_ args:[String]) async throws {
        let media = Media(args[1])
        guard args[2] == "--audio" else { return try await frames(media,Array(args.dropFirst(2))) }
        guard args.count >= 8, let start = Int64(args[3]), let end = Int64(args[4]) else { throw Failure("Invalid audio interval") }
        async let voice = media.incidentAudio(start,end,args[5])
        try await frames(media,Array(args.dropFirst(6)))
        let coverage = try await voice
        try FileHandle.standardOutput.write(contentsOf:JSONEncoder().encode(coverage))
    }

    static func frames(_ media:Media,_ args:[String]) async throws {
        let source = frameGenerator(media.asset)
        let crop = args.count >= 5 && args[0] == "--crop"
        let focus = args[0] == "--focus" ? try JSONDecoder().decode([Int].self,from:Data(args[1].utf8)) : nil
        let begin = crop ? 3 : focus == nil ? 0 : 2
        try check(args.count > begin && (args.count-begin).isMultiple(of:2),"Invalid frame list")
        for i in stride(from:begin,to:args.count,by:2) {
            guard let ms = Int64(args[i]), ms >= 0 else { throw Failure("Invalid frame time") }
            let (image, _) = try await source.image(at:CMTime(value:ms,timescale:1000))
            try autoreleasepool {
                try writeFrame(Media.focused(image,focus),args[i+1])
                if crop && args[i] == args[1] {
                    let rects = try JSONDecoder().decode([[CGFloat]].self,from:Data(args[2].utf8))
                    let dir = URL(fileURLWithPath:args[i+1]).deletingLastPathComponent()
                    for (index,r) in rects.enumerated() {
                        guard r.count == 4, r.allSatisfy({ (0...1).contains($0) }) else { throw Failure("Invalid annotation") }
                        let w = CGFloat(image.width), h = CGFloat(image.height)
                        let rect = CGRect(x:r[0]*w,y:r[1]*h,width:r[2]*w,height:r[3]*h)
                        guard !rect.isEmpty, let box = image.cropping(to:rect.integral) else { throw Failure("Empty annotation") }
                        try writeFrame(box,dir.appendingPathComponent("region-\(index+1).png").path)
                    }
                }
            }
        }
    }

    #if !FIXTURE
    @MainActor static func capture(_ url: URL, _ voice: Bool, _ kind: String, _ value: String) async throws {
        let target = try await Selection.resolve(kind,value)
        signal(SIGINT,SIG_IGN)
        let newMic = voice && AVCaptureDevice.authorizationStatus(for:.audio) != .authorized
        if newMic {
            guard await AVCaptureDevice.requestAccess(for:.audio) else { throw CaptureIssue.microphone }
        }
        let scopeName = kind == "--pick" ? value : String(kind.dropFirst(2))
        var activity: Activity?
        var foreign = false
        if #available(macOS 15.2,*), let scope = target.activityScope(scopeName) {
            if scopeName == "app", let pid = scope.app,
               let menu = ProcessInfo.processInfo.environment["SPKA_MENU_PID"].flatMap(Int32.init) {
                foreign = pid > 0 && menu > 0 && pid != menu
            }
            if InteractionSettings.prepare() { activity = Activity(scope) }
        }
        let options = SCStreamConfiguration()
        let size = target.size
        try check(size.width >= 2 && size.height >= 2, "Empty selection")
        let scale = min(CGFloat(target.filter.pointPixelScale), 2560 / size.width, 2160 / size.height)
        options.width = max(2,Int(size.width * scale) / 2 * 2)
        options.height = max(2,Int(size.height * scale) / 2 * 2)
        if scopeName == "region" {
            try target.area?.validate()
            try Region.configure(options,rect:target.region,size:target.filter.contentRect.size)
        }
        options.minimumFrameInterval = CMTime(value: 1,timescale: 10)
        options.queueDepth = 4
        options.showsCursor = true
        let interactiveArea = kind == "--pick" && target.area != nil
        let areaKey = "confirmedAreaStart"
        let newArea = interactiveArea && (target.area?.needsAccess == true || !UserDefaults.standard.bool(forKey:areaKey))
        let permit = try await StartPermit.request(interactive:kind == "--pick",newArea:newArea,newMic:newMic,
            prepare:{
                if interactiveArea { try await Preparation.check(target.filter,options) }
            },confirm:{ StartBar.confirm(voice:voice) })
        try target.area?.validate()
        options.captureMicrophone = voice
        let sink = try Recorder(url,options.width,options.height,voice,permit:permit)
        let stream = SCStream(filter: target.filter,configuration: options,delegate: sink)
        try stream.addStreamOutput(sink,type: .screen,sampleHandlerQueue: sink.queue)
        if voice { try stream.addStreamOutput(sink,type: .microphone,sampleHandlerQueue: sink.queue) }
        try await stream.startCapture()
        for i in 0...100 {
            try await Task.sleep(for: .milliseconds(100))
            let ready = try sink.queue.sync {
                if let error = sink.error { throw error }
                if sink.userStopped { throw Failure("Stream stopped before recording was ready") }
                return tracksReady(video:sink.last != nil,mic:voice,audio:sink.sound > 0)
            }
            if ready { break }
            try check(i < 100, "Screen or microphone did not start")
        }
        if newArea { UserDefaults.standard.set(true,forKey:areaKey) }
        let input = activity?.start() ?? "off"
        defer { activity?.stop() }
        let outside = badgeSafe(window:scopeName == "window",app:scopeName == "app",foreign:foreign)
        let blocked = input == "off" && InteractionSettings.enabled && InteractionSettings.supported
        print("ready",Int(sink.queue.sync {sink.first!.seconds} * 1000),input,outside ? "badge" : "none",blocked ? "unavailable" : "")
        fflush(stdout)
        let stop = DispatchSemaphore(value: 0)
        let mark = DispatchSemaphore(value:0)
        DispatchQueue.global().async {
            while let line = readLine() {
                if line == "annotate" { mark.signal() } else { break }
            }
            stop.signal()
        }
        var overlay:AnnotationView?
        var closing = false
        defer { closing = true; overlay?.close(nil) }
        let requested = { mark.wait(timeout:.now()) == .success }
        let stopped = { stop.wait(timeout: .now()) == .success }
        let levels = voice && ProcessInfo.processInfo.environment["SPKA_METER"] == "1"
        while !stopped() && !sink.queue.sync(execute: {sink.userStopped}) {
            try await Task.sleep(for: .milliseconds(80))
            if requested() {
                guard overlay == nil, let screen = AnnotationView.display else {
                    Annotation.emit(nil,otherwise:"failed")
                    continue
                }
                let opened = ProcessInfo.processInfo.systemUptime
                let (sample,ms) = sink.queue.sync {
                    sink.resumeScreen = .positiveInfinity
                    return (sink.last!,Int((host()-sink.first!).seconds*1000))
                }
                if let buffer = sample.imageBuffer,
                   let image = CIContext().createCGImage(CIImage(cvPixelBuffer:buffer),from:CIImage(cvPixelBuffer:buffer).extent) {
                    activity?.suspended = true
                    let view = AnnotationView(image,on:screen,ms:ms,opened:opened,history:sink.history.recent(ms),status:voice ? label("마이크 켜짐","Mic on") : label("마이크 꺼짐","Mic off"))
                    overlay = view
                    view.show { note in
                        Annotation.emit(note,otherwise:closing ? "interrupted" : "cancelled")
                        sink.queue.sync { sink.resumeScreen = host()+CMTime(value:1,timescale:10) }
                        activity?.suspended = false
                        overlay = nil
                    }
                } else {
                    sink.queue.sync { sink.resumeScreen = .negativeInfinity }
                    Annotation.emit(nil,otherwise:"failed")
                    NSSound.beep()
                }
            }
            try sink.queue.sync {
                if let error = sink.error { throw error }
                if levels { sink.meter.report(ProcessInfo.processInfo.systemUptime) }
            }
        }
        closing = true
        overlay?.close(nil)
        activity?.stop()
        activity = nil
        if !sink.queue.sync(execute: {sink.userStopped}) {
            try await stream.stopCapture()
        }
        sink.queue.sync {}
        try await sink.finish(host())
    }
    #endif
}
