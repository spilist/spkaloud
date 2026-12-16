import AVFoundation

struct Visual {
    private var previous = [UInt8](repeating:0,count:128*72)
    private var last = -100
    private(set) var changes = [[Int]]()

    mutating func sample(_ frame:CMSampleBuffer, since start:CMTime) {
        let time = (frame.presentationTimeStamp - start).seconds
        guard time.isFinite, time >= 0, time < 604800 else { return }
        let ms = Int((time*1000).rounded())
        guard ms-last >= 80, let pixels = frame.imageBuffer,
              CVPixelBufferLockBaseAddress(pixels,.readOnly) == kCVReturnSuccess else { return }
        defer { CVPixelBufferUnlockBaseAddress(pixels,.readOnly) }
        let bgra = CVPixelBufferGetPixelFormatType(pixels) == kCVPixelFormatType_32BGRA
        guard bgra || [kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange,kCVPixelFormatType_420YpCbCr8BiPlanarFullRange].contains(CVPixelBufferGetPixelFormatType(pixels)),
              let base = bgra ? CVPixelBufferGetBaseAddress(pixels) : CVPixelBufferGetBaseAddressOfPlane(pixels,0) else { return }
        let stride = bgra ? CVPixelBufferGetBytesPerRow(pixels) : CVPixelBufferGetBytesPerRowOfPlane(pixels,0)
        let width = CVPixelBufferGetWidth(pixels), height = CVPixelBufferGetHeight(pixels)
        var peak = 0, total = 0
        for tile in 0..<144 {
            var count = 0
            for y in tile/16*8..<(tile/16+1)*8 {
                let row = base.advanced(by:((2*y+1)*height/144)*stride).assumingMemoryBound(to:UInt8.self)
                for x in tile%16*8..<(tile%16+1)*8 {
                    let i = (2*x+1)*width/256
                    let luma = bgra ? UInt8((Int(row[4*i])+2*Int(row[4*i+1])+Int(row[4*i+2]))/4) : row[i]
                    let index = y*128+x
                    if abs(Int(luma)-Int(previous[index])) >= 24 { count += 1 }
                    previous[index] = luma
                }
            }
            total += count
            peak = max(peak,count)
        }
        defer { last = ms }
        guard last >= 0, peak >= 6 || total >= 96 else { return }
        let score = peak*16+total
        if let prior = changes.last, ms/250 == prior[0]/250 {
            guard score > prior[1] else { return }
            changes.removeLast()
        }
        changes.append([ms,score])
    }
}

extension Media {
    func probe() async throws {
        guard let track = try await asset.loadTracks(withMediaType:.video).first else { throw Failure("Missing video") }
        let duration = try await track.load(.timeRange).end.seconds
        try check(duration.isFinite && duration > 0 && duration < 604800,"Unsupported video duration")
        let audio = try await !asset.loadTracks(withMediaType:.audio).isEmpty
        let data = try JSONSerialization.data(withJSONObject:["durationMs":Int(duration*1000),"microphone":audio] as [String:Any])
        FileHandle.standardOutput.write(data)
    }

    func scan(_ start:Int64,_ end:Int64) async throws {
        guard let track = try await asset.loadTracks(withMediaType:.video).first else { throw Failure("Missing video") }
        let reader = try AVAssetReader(asset:asset)
        let output = AVAssetReaderTrackOutput(track:track,outputSettings:[kCVPixelBufferPixelFormatTypeKey as String:kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange])
        output.alwaysCopiesSampleData = false
        reader.add(output)
        reader.timeRange = CMTimeRange(start:CMTime(value:max(0,start-250),timescale:1000),end:CMTime(value:end,timescale:1000))
        var visual = Visual()
        try check(reader.startReading(),"Cannot decode video")
        while let frame = output.copyNextSampleBuffer() {
            visual.sample(frame,since:.zero)
        }
        try check(reader.status == .completed,"Incomplete video scan")
        FileHandle.standardOutput.write(try JSONEncoder().encode(visual.changes))
    }
}
