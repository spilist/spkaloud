import AppKit
import AVFoundation
import CoreImage

struct SheetSample:Decodable {
    let ms:Int64?
    let noteLabel:String?
    let acted:Bool
}

struct ReviewPlan:Decodable {
    let width:Int64
    let from:Int64
    let to:Int64
    let samples:[SheetSample]
    let sheet:String?
    let voice:String?
    let crop:[Int]?
}

struct AudioCoverage:Encodable {
    let sourceSamples:Int64
    let paddedMs:[[Int64]]

    init(_ gaps:[Range<Int64>], in selection:Range<Int64>, scale:CMTimeScale, range:CMTimeRange) {
        let lo = range.start.convertScale(1000,method:.roundTowardZero).value
        let hi = range.end.convertScale(1000,method:.roundTowardZero).value
        var merged = [[Int64]]()
        var cursor = selection.lowerBound
        var count:Int64 = 0
        for interval in gaps.sorted(by:{ $0.lowerBound < $1.lowerBound }) {
            let gap = interval.clamped(to:selection)
            guard !gap.isEmpty else { continue }
            (cursor,count) = crossGap(cursor,count,gap.lowerBound,gap.upperBound)
            let a = max(lo,CMTime(value:gap.lowerBound,timescale:scale).convertScale(1000,method:.roundTowardNegativeInfinity).value)
            let b = min(hi,CMTime(value:gap.upperBound,timescale:scale).convertScale(1000,method:.roundTowardPositiveInfinity).value)
            guard a < b else { continue }
            if let last = merged.last, a <= last[1] {
                merged[merged.count-1][1] = max(last[1],b)
            } else { merged.append([a,b]) }
        }
        sourceSamples = count + (selection.upperBound-cursor)
        paddedMs = merged
    }
}

struct Media {
    let asset: AVURLAsset

    init(_ path:String) {
        asset = localMovie(path)
    }

    @MainActor func select(_ ms:Int) async throws {
        let (image,_) = try await frameGenerator(asset).image(at:CMTime(value:Int64(ms),timescale:1000))
        guard let screen = AnnotationView.display else { throw Failure("No display") }
        let chosen:Annotation? = await withCheckedContinuation { continuation in
            let view = AnnotationView(image,on:screen,ms:ms,status:"",selecting:true)
            view.show { continuation.resume(returning:$0) }
        }
        guard let chosen else { throw Failure("Selection cancelled") }
        FileHandle.standardOutput.write(try JSONEncoder().encode(chosen.rect))
    }

    static func focused(_ image:CGImage, _ crop:[Int]?, thumbnail:Bool = false) throws -> CGImage {
        guard let c = crop else { return image }
        guard c.count == 4, c.allSatisfy({ (0...10000).contains($0) }),
              c[0]+c[2] <= 10000, c[1]+c[3] <= 10000 else { throw Failure("Invalid crop") }
        let x = (image.width*c[0]+9999)/10000, y = (image.height*c[1]+9999)/10000
        let w = image.width*(c[0]+c[2])/10000-x, h = image.height*(c[1]+c[3])/10000-y
        guard w>0, h>0, let part = image.cropping(to:CGRect(x:x,y:y,width:w,height:h)) else { throw Failure("Empty crop") }
        guard thumbnail else { return part }
        let scale = min(1,320/Double(w),180/Double(h))
        let width = max(1,Int(Double(w)*scale)), height = max(1,Int(Double(h)*scale))
        guard let ctx = CGContext(data:nil,width:width,height:height,bitsPerComponent:8,bytesPerRow:0,
            space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue) else { throw Failure("No preview buffer") }
        ctx.interpolationQuality = .high
        ctx.draw(part,in:CGRect(x:0,y:0,width:width,height:height))
        guard let result = ctx.makeImage() else { throw Failure("No preview") }
        return result
    }

    func export(_ kind:String, _ start:Int64, _ end:Int64, _ file:URL) async throws {
        let range = CMTimeRange(start:CMTime(value:start,timescale:1000),end:CMTime(value:end,timescale:1000))
        try check(start >= 0 && end > start,"Invalid time range")
        if kind == "audio" { _ = try await audio(range,file); return }
        guard let source = try await asset.loadTracks(withMediaType:.video).first else { throw Failure("Missing screen track") }
        let composition = try await videoComposition(source,range)
        let wav = file.deletingLastPathComponent().appendingPathComponent("selected.wav")
        let hasAudio = kind == "video"
        let selected = CMTimeRange(start:.zero,duration:range.duration)
        if hasAudio { _ = try await audio(range,wav) }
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
        let (reader,source,_,_) = try await audioReader()
        var meter = Meter(intervalMs:interval)
        try check(reader.startReading(),"Cannot read audio")
        while let sample = source.copyNextSampleBuffer() { meter.add(sample,since:.zero) }
        try check(reader.status == .completed,"Incomplete audio")
        FileHandle.standardOutput.write(try JSONEncoder().encode(meter.levels))
    }

    private func audioReader() async throws -> (AVAssetReader,AVAssetReaderTrackOutput,AVAudioFormat,AVAssetTrack) {
        guard let track = try await asset.loadTracks(withMediaType:.audio).first else { throw Failure("No microphone track") }
        let reader = try AVAssetReader(asset:asset)
        guard let desc = try await track.load(.formatDescriptions).first,
              let rate = CMAudioFormatDescriptionGetStreamBasicDescription(desc)?.pointee.mSampleRate,
              Meter.sampleRate(rate) != nil,
              let format = AVAudioFormat(commonFormat:.pcmFormatInt16,sampleRate:rate,channels:1,interleaved:true) else { throw Failure("Unsupported audio format") }
        let source = AVAssetReaderTrackOutput(track:track,outputSettings:format.settings)
        reader.add(source)
        return (reader,source,format,track)
    }

    private enum AudioUse { case export, incident, page }

    private func audio(_ range:CMTimeRange, _ file:URL, _ use:AudioUse = .export) async throws -> AudioCoverage {
        let (reader,source,format,track) = try await audioReader()
        var gaps = [Range<Int64>]()
        let scale = CMTimeScale(format.sampleRate)
        let start = range.start.convertScale(scale,method:.roundTowardPositiveInfinity)
        let end = range.end.convertScale(scale,method:.roundTowardPositiveInfinity)
        reader.timeRange = CMTimeRange(start:start,end:end)
        let rate = use == .page ? 16000 : format.sampleRate
        guard let target = AVAudioFormat(commonFormat:.pcmFormatInt16,sampleRate:rate,channels:1,interleaved:true) else { throw Failure("Unsupported output rate") }
        let flac = file.pathExtension == "flac"
        let settings = flac
            ? [AVFormatIDKey:kAudioFormatFLAC, AVSampleRateKey:rate, AVNumberOfChannelsKey:1, AVEncoderBitDepthHintKey:16] as [String:Any]
            : target.settings
        let output = try AVAudioFile(forWriting:file,settings:settings,commonFormat:.pcmFormatInt16,interleaved:true)
        let converter = rate == format.sampleRate ? nil : AVAudioConverter(from:format,to:target)
        try check(rate == format.sampleRate || converter != nil,"Cannot convert microphone audio")
        var encodedFrames:Int64 = 0
        func append(_ pcm:AVAudioPCMBuffer) throws {
            try output.write(from:pcm)
            encodedFrames += Int64(pcm.frameLength)
        }
        var position:Int64 = 0
        let converted = converter.flatMap { _ in AVAudioPCMBuffer(pcmFormat:target,frameCapacity:8192) }
        func write(_ input:AVAudioPCMBuffer?) throws {
            position += Int64(input?.frameLength ?? 0)
            guard let converter else {
                if let input { try append(input) }
                return
            }
            guard let converted else { throw Failure("Cannot allocate audio buffer") }
            var pending = input
            while true {
                var error:NSError?
                let status = converter.convert(to:converted,error:&error) { _,state in
                    if let next = pending {
                        pending = nil
                        state.pointee = .haveData
                        return next
                    }
                    state.pointee = input == nil ? .endOfStream : .noDataNow
                    return nil
                }
                if let error { throw error }
                try check(status != .error,"Cannot convert microphone audio")
                if converted.frameLength > 0 { try append(converted) }
                if status != .haveData {
                    try check(pending == nil,"Unconsumed microphone audio")
                    return
                }
                try check(converted.frameLength > 0,"Audio conversion stalled")
            }
        }
        try check(reader.startReading(),"Cannot read microphone track")
        let limit = end.value-start.value
        let buffer = AVAudioPCMBuffer(pcmFormat:format,frameCapacity:8192)!
        let samples = buffer.int16ChannelData![0]
        func pad(to end:Int64) throws {
            if position < end {
                gaps.append((start.value+position)..<(start.value+end))
            }
            while position < end {
                buffer.frameLength = AVAudioFrameCount(min(8192,end-position))
                memset(samples,0,Int(buffer.frameLength)*2)
                try write(buffer)
            }
        }
        while let sample = source.copyNextSampleBuffer() {
            guard let bytes = sample.dataBuffer else { throw Failure("Audio data unavailable") }
            let offset = sample.presentationTimeStamp.convertScale(scale,method:.roundHalfAwayFromZero).value-start.value
            try pad(to:min(limit,offset))
            let end = min(limit,offset+Int64(sample.numSamples))
            while position < end {
                let count = Int(min(8192,end-position))
                let index = Int(position-offset)
                try check(CMBlockBufferCopyDataBytes(bytes,atOffset:index*2,dataLength:count*2,destination:samples)==0,"Cannot read audio data")
                buffer.frameLength = AVAudioFrameCount(count)
                try write(buffer)
            }
        }
        try check(reader.status == .completed,"Incomplete microphone audio")
        if position == 0 {
            output.close()
            try check(use != .export,"No readable audio in this interval")
            let selection = start.value..<end.value
            return AudioCoverage([selection],in:selection,scale:scale,range:range)
        }
        try pad(to:limit)
        try write(nil)
        output.close()
        if flac {
            let decoded = try AVAudioFile(forReading:file)
            try check(encodedFrames > 0 && decoded.length == encodedFrames && decoded.fileFormat.sampleRate == rate,"Incomplete FLAC. Retry without --flac.")
        }
        for segment in try await track.load(.segments) where segment.isEmpty {
            let span = segment.timeMapping.target
            let a = span.start.convertScale(scale,method:.roundTowardPositiveInfinity).value
            let b = span.end.convertScale(scale,method:.roundTowardPositiveInfinity).value
            if a < b { gaps.append(a..<b) }
        }
        let coverage = AudioCoverage(gaps,in:start.value..<end.value,scale:scale,range:range)
        try check(use != .export || coverage.sourceSamples > 0,"No readable audio in this interval")
        return coverage
    }

    func incidentAudio(_ start:Int64,_ end:Int64,_ path:String) async throws -> AudioCoverage {
        try check(start >= 0 && end > start,"Invalid time range")
        let range = CMTimeRange(start:CMTime(value:start,timescale:1000),end:CMTime(value:end,timescale:1000))
        return try await audio(range,URL(fileURLWithPath:path),.incident)
    }

    func transcribeAudio(_ start:Int64,_ end:Int64,_ path:String) async throws -> AudioCoverage {
        try check(start >= 0 && end > start,"Invalid time range")
        let range = CMTimeRange(start:CMTime(value:start,timescale:1000),end:CMTime(value:end,timescale:1000))
        let coverage = try await audio(range,URL(fileURLWithPath:path),.page)
        try check(coverage.sourceSamples > 0,"No readable audio in this interval")
        return coverage
    }

    private func voice(_ plan:ReviewPlan) async throws -> AudioCoverage? {
        guard let path = plan.voice else { return nil }
        let range = CMTimeRange(start:CMTime(value:plan.from,timescale:1000),end:CMTime(value:plan.to,timescale:1000))
        return try await audio(range,URL(fileURLWithPath:path),.page)
    }

    @MainActor func review() async throws {
        while let line = readLine() {
            let plan = try JSONDecoder().decode(ReviewPlan.self,from:Data(line.utf8))
            async let coverage = voice(plan)
            let frames = try await overview(plan.width,plan.from,plan.to,plan.samples,plan.sheet,plan.crop)
            var result:[String:Any] = ["frames":frames]
            if let audio = try await coverage {
                result["sourceSamples"] = audio.sourceSamples
                result["paddedMs"] = audio.paddedMs
            }
            var data = try JSONSerialization.data(withJSONObject:result)
            data.append(10)
            try FileHandle.standardOutput.write(contentsOf:data)
        }
    }

    @MainActor private func overview(_ width:Int64, _ from:Int64, _ end:Int64, _ samples:[SheetSample], _ sheet:String?,_ crop:[Int]?) async throws -> [[String:Any]] {
        try check(width > 0 && from >= 0 && end > from && (end-from-1)/width < 12 && samples.count == Int((end-from-1)/width)+1,"Invalid overview")
        let source = frameGenerator(asset)
        if crop == nil { source.maximumSize = CGSize(width:320,height:180) }
        var frames = [(Int64,CGImage,Int)]()
        var previous = [UInt8]()
        for start in stride(from:from,to:end,by:Int(width)) {
            let span = min(width,end-start)
            var best:(Int64,CGImage,Int)?
            let sample = samples[frames.count].ms
            for index in 0..<(sample == nil && span > 500 ? 4 : 1) {
                let ms = sample ?? (start + span * Int64(index)/4)
                try check(ms >= start && ms < start+span,"Frame outside preview")
                let (original,_) = try await source.image(at:CMTime(value:ms,timescale:1000))
                let image = try Self.focused(original,crop,thumbnail:true)
                let pixels = try Self.luminance(image)
                let delta = zip(previous,pixels).reduce(0) { $0 + abs(Int($1.0)-Int($1.1)) }
                if best == nil || delta > best!.2 { best = (ms,image,delta) }
                previous = pixels
            }
            if let best { frames.append(best) }
        }
        var visible = [Int]()
        var result = [[String:Any]]()
        var last:Data?
        for (i,frame) in frames.enumerated() {
            let pixels = frame.1.dataProvider?.data as Data?
            let same = pixels != nil && pixels == last
            let shown = !foldSample(same:same,marked:samples[i].noteLabel != nil,acted:samples[i].acted)
            if shown { visible.append(i) }
            result.append(["ms":frame.0,"change":frame.2,"shown":shown,"cell":visible.count-1])
            last = pixels
        }
        if let sheet { try Self.draw(frames,samples,visible,URL(fileURLWithPath:sheet)) }
        return result
    }

    private static func luminance(_ image:CGImage) throws -> [UInt8] {
        guard let ctx = CGContext(data:nil,width:32,height:18,bitsPerComponent:8,bytesPerRow:32,space:CGColorSpaceCreateDeviceGray(),bitmapInfo:CGImageAlphaInfo.none.rawValue) else { throw Failure("No preview buffer") }
        ctx.draw(image,in:CGRect(x:0,y:0,width:32,height:18))
        return Array(UnsafeBufferPointer(start:ctx.data!.assumingMemoryBound(to:UInt8.self),count:576))
    }

    @MainActor private static func draw(_ frames:[(Int64,CGImage,Int)],_ samples:[SheetSample],_ visible:[Int],_ url:URL) throws {
        let columns = min(3,visible.count)
        let rows = (visible.count+columns-1)/columns
        let width = 332*columns+12, height = 216*rows+12
        guard let bitmap = NSBitmapImageRep(bitmapDataPlanes:nil,pixelsWide:width,pixelsHigh:height,bitsPerSample:8,samplesPerPixel:4,hasAlpha:true,isPlanar:false,colorSpaceName:.deviceRGB,bytesPerRow:0,bitsPerPixel:0),
              let context = NSGraphicsContext(bitmapImageRep:bitmap) else { throw Failure("Preview unavailable") }
        NSGraphicsContext.saveGraphicsState()
        defer { NSGraphicsContext.restoreGraphicsState() }
        NSGraphicsContext.current = context
        NSColor.white.setFill()
        NSRect(x:0,y:0,width:width,height:height).fill()
        for (i,index) in visible.enumerated() {
            let (ms,image,_) = frames[index]
            let repeats = (i+1 < visible.count ? visible[i+1] : frames.count)-index
            let x = 12+i%columns*332, y = height-12-i/columns*216
            context.cgContext.draw(image,in:CGRect(x:x+(320-image.width)/2,y:y-90-image.height/2,width:image.width,height:image.height))
            let stamp = clockLabel(Int(ms))
            if let title = samples[index].noteLabel {
                NSColor(red:0.74,green:0.30,blue:0.03,alpha:1).setFill()
                NSRect(x:x+126,y:y-196,width:9,height:9).fill()
                (title as NSString).draw(at:NSPoint(x:x+141,y:y-200),withAttributes:[.font:NSFont.systemFont(ofSize:14,weight:.medium),.foregroundColor:NSColor.black])
            }
            if repeats > 1 {
                ("×\(repeats)" as NSString).draw(at:NSPoint(x:x+275,y:y-200),withAttributes:[.font:NSFont.systemFont(ofSize:14,weight:.medium),.foregroundColor:NSColor.darkGray])
            }
            (stamp as NSString).draw(at:NSPoint(x:x,y:y-200),withAttributes:[.font:NSFont.monospacedDigitSystemFont(ofSize:14,weight:.medium),.foregroundColor:NSColor.black])
        }
        guard let data = bitmap.representation(using:.png,properties:[:]) else { throw Failure("Unable to encode preview") }
        try data.write(to:url,options:.withoutOverwriting)
    }
}
