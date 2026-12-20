import AVFoundation
import Accelerate

struct Meter {
    private var peaks = [Float?]()
    private let decodedInterval:Double?

    init(intervalMs:Int? = nil) { decodedInterval = intervalMs.map { Double($0)/1000 } }
    private var through = 0.0
    private var gaps = [[Int]]()
    private var gap = 0.0
    private var hot = 0.0
    private var longestHot = 0.0
    private var window: Float = -1
    private var previous = -1
    private var last = 0.0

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

    mutating func add(_ sample:CMSampleBuffer, since start:CMTime) {
        let time = (sample.presentationTimeStamp - start).seconds
        guard let format = sample.formatDescription?.audioStreamBasicDescription,
              format.mFormatID == kAudioFormatLinearPCM,
              format.mFormatFlags & kAudioFormatFlagIsBigEndian == 0 else { return }
        let duration = Double(sample.numSamples)/format.mSampleRate
        guard time.isFinite, time >= 0, duration.isFinite, duration > 0 else { return }
        gap = max(gap,time-through)
        if time-through >= 0.05 {
            gaps.append([Int(through*1000),Int(time*1000)])
            hot = 0
        }
        through = max(through,time+duration)
        var peak:Float = -1
        let float = format.mFormatFlags & kAudioFormatFlagIsFloat != 0
        let signed = format.mFormatFlags & kAudioFormatFlagIsSignedInteger != 0
        try? sample.withAudioBufferList { buffers,_ in
            for buffer in buffers {
                guard let data = buffer.mData, buffer.mDataByteSize > 0 else { continue }
                let size = Int(buffer.mDataByteSize)
                var value:Float = 0
                switch (format.mBitsPerChannel,decodedInterval) {
                case (32,_) where float:
                    vDSP_maxmgv(data.assumingMemoryBound(to:Float.self),1,&value,vDSP_Length(size/4))
                case (16,let interval?) where signed:
                    let data = data.assumingMemoryBound(to:Int16.self)
                    var pos = 0
                    while pos < size/2 {
                        let t = time + Double(pos)/format.mSampleRate
                        guard t < 604800, t/interval < 604800 else { break }
                        let index = Int(t/interval)
                        let stop = min(size/2,pos+max(1,Int(((Double(index+1)*interval-t)*format.mSampleRate).rounded())))
                        var top:UInt16 = 0
                        for i in pos..<stop { top = max(top,data[i].magnitude) }
                        record(Float(top)/32768,index)
                        pos = stop
                    }
                    continue
                case (16,nil) where signed:
                    for x in UnsafeBufferPointer(start:data.assumingMemoryBound(to:Int16.self),count:size/2) {
                        value = max(value,Float(x.magnitude)/32768)
                    }
                case (32,_) where signed:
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
        record(peak,Int(time/(decodedInterval ?? 1)))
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
