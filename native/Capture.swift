import Foundation
import ScreenCaptureKit
import AVFoundation
import AppKit


func check(_ ok: Bool, _ message: String) throws {
    if !ok { throw Failure(message) }
}

func host() -> CMTime { CMClockGetTime(CMClockGetHostTimeClock()) }

final class Recorder: NSObject, SCStreamOutput, SCStreamDelegate {
    let queue = DispatchQueue(label: "spka.samples")
    let writer: AVAssetWriter
    let video: AVAssetWriterInput
    let mic: AVAssetWriterInput?
    var first: CMTime?
    var last: CMSampleBuffer?
    var visual = Visual()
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
        if screen { last = sample; visual.sample(sample,since:first!) } else { sound += 1; meter.add(sample,since:first!) }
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
            case "probe" where args.count == 2: try await Media(args[1]).probe()
            case "scan" where args.count == 4:
                guard let start = Int64(args[2]), let end = Int64(args[3]) else { throw Failure("Invalid scan") }
                try await Media(args[1]).scan(start,end)
            case "frame" where args.count >= 4 && args.count.isMultiple(of:2): try await frames(args)
            case "overview" where (4...5).contains(args.count):
                guard let width = Int64(args[2]), let duration = Int64(args[3]) else { throw Failure("Invalid preview") }
                try await Media(args[1]).overview(width,duration,args.count == 5 ? args[4] : nil)
            case "clip", "audio", "video", "silent":
                guard args.count == 5, let lo = Int64(args[2]), let hi = Int64(args[3]) else { throw Failure("Invalid interval") }
                try await Media(args[1]).export(args[0],lo,hi,URL(fileURLWithPath:args[4]))
            default: throw Failure("Use spka")
            }
        } catch { captureExit(error) }
    }

    static func frames(_ args:[String]) async throws {
        let source = AVAssetImageGenerator(asset:Media(args[1]).asset)
        source.appliesPreferredTrackTransform = true
        source.requestedTimeToleranceBefore = .zero
        source.requestedTimeToleranceAfter = .zero
        for i in stride(from:2,to:args.count,by:2) {
            guard let ms = Int64(args[i]), ms >= 0 else { throw Failure("Invalid frame time") }
            let (image, _) = try await source.image(at:CMTime(value:ms,timescale:1000))
            try autoreleasepool {
                guard let data = NSBitmapImageRep(cgImage:image).representation(using:.png,properties:[:]) else { throw Failure("Cannot encode frame") }
                try data.write(to:URL(fileURLWithPath:args[i+1]),options:.withoutOverwriting)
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
        if #available(macOS 15.2,*), let scope = target.activityScope(scopeName), InteractionSettings.prepare() {
            activity = Activity(scope)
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
        print("ready",Int(sink.queue.sync {sink.first!.seconds} * 1000),input)
        fflush(stdout)
        let stop = DispatchSemaphore(value: 0)
        DispatchQueue.global().async { _ = readLine(); stop.signal() }
        let stopped = { stop.wait(timeout: .now()) == .success }
        let levels = voice && ProcessInfo.processInfo.environment["SPKA_METER"] == "1"
        while !stopped() && !sink.queue.sync(execute: {sink.userStopped}) {
            try await Task.sleep(for: .milliseconds(80))
            try sink.queue.sync {
                if let error = sink.error { throw error }
                if levels { sink.meter.report(ProcessInfo.processInfo.systemUptime) }
            }
        }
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
