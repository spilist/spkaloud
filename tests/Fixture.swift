import AVFoundation
import Foundation

@main struct Fixture {
    static func main() async throws {
        if ProcessInfo.processInfo.environment["CANCEL"] != nil { exit(2) }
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
        print("ready",Int(host().seconds * 1000))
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
