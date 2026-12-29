import AVFoundation
import CoreImage
import os

struct EarlierFrame {
    let ms:Int
    let jpeg:Data
}

final class FrameHistory {
    private let worker = DispatchQueue(label:"spka.history",qos:.utility)
    private let available = DispatchSemaphore(value:1)
    private var last = -500
    private let stored = OSAllocatedUnfairLock(initialState:[EarlierFrame]())
    private lazy var context = CIContext(options:[.cacheIntermediates:false])

    func remember(_ previous:CMSampleBuffer, before ms:Int, since start:CMTime) {
        guard ms-last >= 500, let image = previous.imageBuffer,
              available.wait(timeout:.now()) == .success else { return }
        last = ms
        let stamp = max(ms-100,Int(ceil((previous.presentationTimeStamp-start).seconds*1000)))
        worker.async { [self] in
            defer { available.signal() }
            autoreleasepool {
                let source = CIImage(cvPixelBuffer:image)
                let scale = min(1,1152/max(source.extent.width,source.extent.height))
                let small = source.transformed(by:CGAffineTransform(scaleX:scale,y:scale))
                guard let jpeg = context.jpegRepresentation(of:small,colorSpace:CGColorSpaceCreateDeviceRGB()),
                      jpeg.count <= 512*1024 else { return }
                stored.withLock { frames in
                    frames.removeAll { $0.ms < rewindNote(ms) }
                    frames.append(EarlierFrame(ms:stamp,jpeg:jpeg))
                    if frames.count > 10 { frames.removeFirst() }
                }
            }
        }
    }

    func recent(_ ms:Int) -> [EarlierFrame] {
        stored.withLock { frames in frames.filter { $0.ms >= rewindNote(ms) && $0.ms < ms } }
    }
}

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
        changes.append([ms,score])
    }
}

extension Media {
    func probe() async throws {
        let video = try await asset.loadTracks(withMediaType:.video).first
        let audio = try await asset.loadTracks(withMediaType:.audio).first
        guard video != nil || audio != nil else { throw Failure("Missing media") }
        let duration = try await asset.load(.duration).seconds
        try check(duration.isFinite && duration > 0 && duration < 604800,"Unsupported media duration")
        let data = try JSONSerialization.data(withJSONObject:["durationMs":Int(duration*1000),"microphone":audio != nil] as [String:Any])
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
