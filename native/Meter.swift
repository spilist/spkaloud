import AVFoundation
import Accelerate

struct Meter {
    private var peaks = [Float?]()
    private let intervalMs:Int

    private var through = 0.0
    private var gaps = [[Int]]()
    private var gap = 0.0
    private var hot = 0.0
    private var longestHot = 0.0
    private var window: Float = -1
    private var previous = -1
    private var last = 0.0

    init(intervalMs:Int = 1000) { self.intervalMs = min(max(1,intervalMs),604_800_000) }

    static func sampleRate(_ rate:Double) -> Int? {
        (1000...384000).contains(rate) ? Int(exactly:rate) : nil
    }

    private static func decibels(_ value:Float) -> Int {
        Int(min(0,20 * log10(max(0.000001,value))).rounded())
    }

    var levels:[Int?] { peaks.map { $0.map(Self.decibels) } }

    func summary(_ duration:Double) throws -> String {
        var missing = gaps
        if duration-through >= 0.05 { missing.append([Int(through*1000),Int(duration*1000)]) }
        let data = try JSONSerialization.data(withJSONObject:[
            "seconds":levels,
            "gapsMs":missing,
            "gapMs":Int(max(gap,duration-through)*1000),
            "hotMs":Int(longestHot*1000)
        ] as [String:Any])
        return String(decoding:data,as:UTF8.self)
    }

    private mutating func record(_ peak:Float,_ index:Int) {
        while peaks.count <= index { peaks.append(nil) }
        peaks[index] = max(peaks[index] ?? 0,peak)
    }

    private static func maximum<T:FixedWidthInteger & SignedInteger>(_ type:T.Type,_ data:UnsafeMutableRawPointer,_ range:Range<Int>) -> Float {
        let samples = data.assumingMemoryBound(to:T.self).advanced(by:range.lowerBound)
        var top:T.Magnitude = 0
        for i in 0..<range.count { top = max(top,samples[i].magnitude) }
        return Float(top)/Float(T.min.magnitude)
    }

    mutating func add(_ sample:CMSampleBuffer, since start:CMTime) {
        let elapsed = sample.presentationTimeStamp - start
        let time = elapsed.seconds
        guard let format = sample.formatDescription?.audioStreamBasicDescription,
              format.mFormatID == kAudioFormatLinearPCM,
              format.mFormatFlags & kAudioFormatFlagIsBigEndian == 0,
              let rate = Self.sampleRate(format.mSampleRate),
              time >= 0, time < 604800, sample.numSamples > 0 else { return }
        let duration = Double(sample.numSamples)/format.mSampleRate
        gap = max(gap,time-through)
        if time-through >= 0.05 {
            gaps.append([Int(through*1000),Int(time*1000)])
            hot = 0
        }
        through = max(through,time+duration)
        var peak:Float = -1
        let float = format.mFormatFlags & kAudioFormatFlagIsFloat != 0
        let signed = format.mFormatFlags & kAudioFormatFlagIsSignedInteger != 0
        let width = rate * intervalMs
        let origin = Int(elapsed.convertScale(CMTimeScale(rate*1000),method:.roundTowardNegativeInfinity).value)
        try? sample.withAudioBufferList { buffers,_ in
            for buffer in buffers {
                let channels = Int(buffer.mNumberChannels)
                let stride = channels * Int(format.mBitsPerChannel / 8)
                guard let data = buffer.mData, stride > 0, stride == format.mBytesPerFrame else { continue }
                let limit = min(sample.numSamples,Int(buffer.mDataByteSize)/stride)
                var frame = 0
                while frame < limit {
                    let slice = meterSlice(origin + frame*1000,width)
                    guard slice.index < 604800 else { break }
                    let next = min(limit,frame + slice.frames)
                    let range = frame*channels..<next*channels
                    var value:Float = 0
                    switch format.mBitsPerChannel {
                    case 32 where float:
                        let source = data.assumingMemoryBound(to:Float.self).advanced(by:range.lowerBound)
                        vDSP_maxmgv(source,1,&value,vDSP_Length(range.count))
                    case 16 where signed: value = Self.maximum(Int16.self,data,range)
                    case 32 where signed: value = Self.maximum(Int32.self,data,range)
                    default: return
                    }
                    if value.isFinite {
                        record(value,slice.index)
                        peak = max(peak,value)
                    }
                    frame = next
                }
            }
        }
        guard peak >= 0 else { return }
        window = max(window,peak)
        hot = peak >= 0.99 ? hot+duration : 0
        longestHot = max(longestHot,hot)
    }

    mutating func report(_ now:Double) {
        guard now-last >= 0.25, !peaks.isEmpty else { return }
        last = now
        let level = min(8,max(0,(Self.decibels(window)+60)/7))
        window = 0
        if previous != level {
            previous = level
            print("level",level)
            fflush(stdout)
        }
    }
}
