import AppKit
import AVFoundation
import CoreImage

struct SheetSample:Decodable {
    let ms:Int64?
    let marks:Int
}

struct Media {
    let asset: AVURLAsset

    init(_ path:String) {
        asset = localMovie(path)
    }

    func export(_ kind:String, _ start:Int64, _ end:Int64, _ file:URL) async throws {
        let range = CMTimeRange(start:CMTime(value:start,timescale:1000),end:CMTime(value:end,timescale:1000))
        try check(start >= 0 && end > start,"Invalid time range")
        if kind == "audio" { return try await audio(range,file) }
        let composition = AVMutableComposition()
        guard let source = try await asset.loadTracks(withMediaType:.video).first,
              let video = composition.addMutableTrack(withMediaType:.video,preferredTrackID:kCMPersistentTrackID_Invalid) else { throw Failure("Missing screen track") }
        video.preferredTransform = try await source.load(.preferredTransform)
        try video.insertTimeRange(range,of:source,at:.zero)
        let wav = file.deletingLastPathComponent().appendingPathComponent("selected.wav")
        let tracks = try await asset.loadTracks(withMediaType:.audio)
        let hasAudio = kind != "silent" && !tracks.isEmpty
        let selected = CMTimeRange(start:.zero,duration:range.duration)
        if hasAudio { try await audio(range,wav) }
        let sound = AVURLAsset(url:wav)
        defer { withExtendedLifetime(sound) {} }
        if hasAudio {
            guard let voice = try await sound.loadTracks(withMediaType:.audio).first,
                  let input = composition.addMutableTrack(withMediaType:.audio,preferredTrackID:kCMPersistentTrackID_Invalid) else { throw Failure("Missing audio excerpt") }
            let length = try await voice.load(.timeRange).duration
            try input.insertTimeRange(CMTimeRange(start:.zero,duration:min(length,selected.duration)),of:voice,at:.zero)
        }
        guard let exporter = AVAssetExportSession(asset:composition,presetName:AVAssetExportPresetHighestQuality) else {
            throw Failure("Video export unavailable")
        }
        let render = try await AVMutableVideoComposition.videoComposition(with:composition) { request in
            request.finish(with:request.sourceImage,context:nil)
        }
        let rate = try await source.load(.nominalFrameRate)
        let fps = rate.isFinite ? min(120,max(10,Double(rate))) : 10
        render.sourceTrackIDForFrameTiming = kCMPersistentTrackID_Invalid
        render.frameDuration = CMTime(seconds:1/fps,preferredTimescale:60000)
        exporter.videoComposition = render
        exporter.timeRange = selected
        try await exporter.export(to:file,as:.mp4)
        if hasAudio { try FileManager.default.removeItem(at:wav) }
    }

    func levels(_ interval:Int) async throws {
        let (reader,source,_) = try await audioReader()
        var meter = Meter(intervalMs:interval)
        try check(reader.startReading(),"Cannot read audio")
        while let sample = source.copyNextSampleBuffer() { meter.add(sample,since:.zero) }
        try check(reader.status == .completed,"Incomplete audio")
        FileHandle.standardOutput.write(try JSONEncoder().encode(meter.levels))
    }

    private func audioReader() async throws -> (AVAssetReader,AVAssetReaderTrackOutput,AVAudioFormat) {
        guard let track = try await asset.loadTracks(withMediaType:.audio).first else { throw Failure("No microphone track") }
        let reader = try AVAssetReader(asset:asset)
        guard let desc = try await track.load(.formatDescriptions).first,
              let rate = CMAudioFormatDescriptionGetStreamBasicDescription(desc)?.pointee.mSampleRate,
              rate >= 1000, rate <= 384000, rate.rounded() == rate,
              let format = AVAudioFormat(commonFormat:.pcmFormatInt16,sampleRate:rate,channels:1,interleaved:true) else { throw Failure("Unsupported audio format") }
        let source = AVAssetReaderTrackOutput(track:track,outputSettings:format.settings)
        reader.add(source)
        return (reader,source,format)
    }

    private func audio(_ range:CMTimeRange, _ file:URL) async throws {
        let (reader,source,format) = try await audioReader()
        let scale = CMTimeScale(format.sampleRate)
        let start = range.start.convertScale(scale,method:.roundTowardPositiveInfinity)
        let end = range.end.convertScale(scale,method:.roundTowardPositiveInfinity)
        reader.timeRange = CMTimeRange(start:start,end:end)
        let output = try AVAudioFile(forWriting:file,settings:format.settings,commonFormat:.pcmFormatInt16,interleaved:true)
        try check(reader.startReading(),"Cannot read microphone track")
        let limit = end.value-start.value
        let buffer = AVAudioPCMBuffer(pcmFormat:format,frameCapacity:8192)!
        let samples = buffer.int16ChannelData![0]
        func pad(to end:Int64) throws {
            while output.framePosition < end {
                buffer.frameLength = AVAudioFrameCount(min(8192,end-output.framePosition))
                memset(samples,0,Int(buffer.frameLength)*2)
                try output.write(from:buffer)
            }
        }
        var written = false
        while let sample = source.copyNextSampleBuffer() {
            guard let bytes = sample.dataBuffer else { throw Failure("Audio data unavailable") }
            let offset = sample.presentationTimeStamp.convertScale(scale,method:.roundHalfAwayFromZero).value-start.value
            try pad(to:min(limit,offset))
            let end = min(limit,offset+Int64(sample.numSamples))
            while output.framePosition < end {
                let count = Int(min(8192,end-output.framePosition))
                let index = Int(output.framePosition-offset)
                try check(CMBlockBufferCopyDataBytes(bytes,atOffset:index*2,dataLength:count*2,destination:samples)==0,"Cannot read audio data")
                buffer.frameLength = AVAudioFrameCount(count)
                try output.write(from:buffer)
                written = true
            }
        }
        try check(reader.status == .completed && written,"No readable audio in this interval")
        try pad(to:limit)
    }

    @MainActor func overview(_ width:Int64, _ from:Int64, _ end:Int64, _ samples:[SheetSample], _ sheet:String?) async throws {
        try check(width > 0 && from >= 0 && end > from && (end-from-1)/width < 12 && samples.count == Int((end-from-1)/width)+1,"Invalid overview")
        let source = AVAssetImageGenerator(asset:asset)
        source.appliesPreferredTrackTransform = true
        source.maximumSize = CGSize(width:320,height:180)
        source.requestedTimeToleranceBefore = .zero
        source.requestedTimeToleranceAfter = .zero
        var frames = [(Int64,CGImage,Int)]()
        var previous = [UInt8]()
        for start in stride(from:from,to:end,by:Int(width)) {
            let span = min(width,end-start)
            var best:(Int64,CGImage,Int)?
            let sample = samples[frames.count].ms
            for index in 0..<(sample == nil && span > 500 ? 4 : 1) {
                let ms = sample ?? (start + span * Int64(index)/4)
                try check(ms >= start && ms < start+span,"Frame outside preview")
                let (image,_) = try await source.image(at:CMTime(value:ms,timescale:1000))
                let pixels = try Self.luminance(image)
                let delta = zip(previous,pixels).reduce(0) { $0 + abs(Int($1.0)-Int($1.1)) }
                if best == nil || delta > best!.2 { best = (ms,image,delta) }
                previous = pixels
            }
            if let best { frames.append(best) }
        }
        if let sheet { try Self.draw(frames,samples,URL(fileURLWithPath:sheet)) }
        let data = try JSONSerialization.data(withJSONObject:frames.map { ["ms":$0.0,"change":Int64($0.2)] })
        FileHandle.standardOutput.write(data)
    }

    private static func luminance(_ image:CGImage) throws -> [UInt8] {
        guard let ctx = CGContext(data:nil,width:32,height:18,bitsPerComponent:8,bytesPerRow:32,space:CGColorSpaceCreateDeviceGray(),bitmapInfo:CGImageAlphaInfo.none.rawValue) else { throw Failure("No preview buffer") }
        ctx.draw(image,in:CGRect(x:0,y:0,width:32,height:18))
        return Array(UnsafeBufferPointer(start:ctx.data!.assumingMemoryBound(to:UInt8.self),count:576))
    }

    @MainActor private static func draw(_ frames:[(Int64,CGImage,Int)],_ samples:[SheetSample],_ url:URL) throws {
        let columns = min(3,frames.count)
        let rows = (frames.count+columns-1)/columns
        let width = 332*columns+12, height = 216*rows+12
        guard let bitmap = NSBitmapImageRep(bitmapDataPlanes:nil,pixelsWide:width,pixelsHigh:height,bitsPerSample:8,samplesPerPixel:4,hasAlpha:true,isPlanar:false,colorSpaceName:.deviceRGB,bytesPerRow:0,bitsPerPixel:0),
              let context = NSGraphicsContext(bitmapImageRep:bitmap) else { throw Failure("Preview unavailable") }
        NSGraphicsContext.saveGraphicsState()
        defer { NSGraphicsContext.restoreGraphicsState() }
        NSGraphicsContext.current = context
        NSColor.white.setFill()
        NSRect(x:0,y:0,width:width,height:height).fill()
        for (i,(ms,image,_)) in frames.enumerated() {
            let x = 12+i%columns*332, y = height-12-i/columns*216
            context.cgContext.draw(image,in:CGRect(x:x+(320-image.width)/2,y:y-90-image.height/2,width:image.width,height:image.height))
            let stamp = String(format:"%02lld:%02lld.%03lld",ms/60000,ms/1000%60,ms%1000)
            if samples[i].marks > 0 {
                NSColor(red:0.74,green:0.30,blue:0.03,alpha:1).setFill()
                NSRect(x:x+126,y:y-196,width:9,height:9).fill()
                let count = samples[i].marks
                let title = label("메모 " + String(count),count == 1 ? "1 note" : String(count) + " notes")
                (title as NSString).draw(at:NSPoint(x:x+141,y:y-200),withAttributes:[.font:NSFont.systemFont(ofSize:14,weight:.medium),.foregroundColor:NSColor.black])
            }
            (stamp as NSString).draw(at:NSPoint(x:x,y:y-200),withAttributes:[.font:NSFont.monospacedDigitSystemFont(ofSize:14,weight:.medium),.foregroundColor:NSColor.black])
        }
        guard let data = bitmap.representation(using:.png,properties:[:]) else { throw Failure("Unable to encode preview") }
        try data.write(to:url,options:.withoutOverwriting)
    }
}
