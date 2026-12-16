import AVFoundation
import Accelerate

struct Meter {
    private var seconds = [Float?]()
    private var through = 0.0
    private var gap = 0.0
    private var hot = 0.0
    private var longestHot = 0.0
    private var window: Float = -1
    private var previous = -1
    private var last = 0.0

    private static func decibels(_ value:Float) -> Int {
        Int(min(0,20 * log10(max(0.000001,value))).rounded())
    }

    func summary(_ duration:Double) throws -> String {
        let levels = seconds.map { $0.map(Self.decibels) }
        let data = try JSONSerialization.data(withJSONObject:[
            "seconds":levels,
            "gapMs":Int(max(gap,duration-through)*1000),
            "hotMs":Int(longestHot*1000)
        ] as [String:Any])
        return String(decoding:data,as:UTF8.self)
    }

    mutating func add(_ sample:CMSampleBuffer, since start:CMTime) {
        let time = (sample.presentationTimeStamp - start).seconds
        guard let format = sample.formatDescription?.audioStreamBasicDescription,
              format.mFormatID == kAudioFormatLinearPCM,
              format.mFormatFlags & kAudioFormatFlagIsBigEndian == 0 else { return }
        let duration = Double(sample.numSamples)/format.mSampleRate
        guard time.isFinite, time >= 0, duration.isFinite, duration > 0 else { return }
        gap = max(gap,time-through)
        if time-through > 0.05 { hot = 0 }
        through = max(through,time+duration)
        var peak:Float = -1
        let float = format.mFormatFlags & kAudioFormatFlagIsFloat != 0
        let signed = format.mFormatFlags & kAudioFormatFlagIsSignedInteger != 0
        try? sample.withAudioBufferList { buffers,_ in
            for buffer in buffers {
                guard let data = buffer.mData, buffer.mDataByteSize > 0 else { continue }
                let size = Int(buffer.mDataByteSize)
                var value:Float = 0
                switch format.mBitsPerChannel {
                case 32 where float:
                    vDSP_maxmgv(data.assumingMemoryBound(to:Float.self),1,&value,vDSP_Length(size/4))
                case 16 where signed:
                    for x in UnsafeBufferPointer(start:data.assumingMemoryBound(to:Int16.self),count:size/2) {
                        value = max(value,Float(x.magnitude)/32768)
                    }
                case 32 where signed:
                    for x in UnsafeBufferPointer(start:data.assumingMemoryBound(to:Int32.self),count:size/4) {
                        value = max(value,Float(x.magnitude)/2147483648)
                    }
                default: continue
                }
                if value.isFinite { peak = max(peak,value) }
            }
        }
        guard peak >= 0, time < 604800 else { return }
        window = max(window,peak)
        hot = peak >= 0.99 ? hot+duration : 0
        longestHot = max(longestHot,hot)
        let index = Int(time)
        while seconds.count <= index { seconds.append(nil) }
        seconds[index] = max(seconds[index] ?? 0,peak)
    }

    mutating func report(_ now:Double) {
        guard now-last >= 0.25, !seconds.isEmpty else { return }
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
