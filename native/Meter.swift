import AVFoundation
import Accelerate

struct Meter {
    private var high: Float = -1
    private var window: Float = -1
    private var previous = -1
    private var last = 0.0

    private static func decibels(_ value:Float) -> Int {
        Int(min(0,20 * log10(max(0.000001,value))).rounded())
    }

    var peak: String { high < 0 ? "unknown" : String(Self.decibels(high)) }

    mutating func add(_ sample:CMSampleBuffer) {
        guard let format = sample.formatDescription?.audioStreamBasicDescription,
              format.mFormatID == kAudioFormatLinearPCM,
              format.mFormatFlags & kAudioFormatFlagIsBigEndian == 0 else { return }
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
                if value.isFinite {
                    high = max(high,value)
                    window = max(window,value)
                }
            }
        }
    }

    mutating func report(_ now:Double) {
        guard now-last >= 0.25, high >= 0 else { return }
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
