import AppKit

@main @MainActor struct ReviewMeasure {
    static func input(_ folder:URL, _ minutes:Int) throws {
        let movie = folder.appendingPathComponent("recording.mp4")
        let sample = URL(fileURLWithPath:"docs/sample/2026-12-17-06-04-46-633/recording.mp4")
        try FileManager.default.copyItem(at:sample,to:movie)
        let duration = minutes*60000
        let manifest:[String:Any] = [
            "durationMs":duration,
            "bytes":try movie.resourceValues(forKeys:[.fileSizeKey]).fileSize!,
            "changes":stride(from:0,to:duration,by:400).map { [$0,500] },
            "microphone":true,
            "audio":["seconds":(0..<minutes*60).map { $0.isMultiple(of:2) ? -9 : -80 }]
        ]
        try JSONSerialization.data(withJSONObject:manifest).write(to:folder.appendingPathComponent("manifest.json"))
        var events = ""
        for ms in stride(from:0,to:duration,by:200) {
            let kind = ms.isMultiple(of:60000) ? "annotation" : ms.isMultiple(of:1000) ? "click" : "drag"
            events += "{\"ms\":\(ms),\"kind\":\"\(kind)\"}\n"
        }
        try events.write(to:folder.appendingPathComponent("events.jsonl"),atomically:false,encoding:.utf8)
    }

    static func elapsed(_ start:UInt64) -> Double {
        Double(DispatchTime.now().uptimeNanoseconds-start)/1e6
    }

    static func measure(_ folder:URL, _ minutes:Int) async throws {
        try FileManager.default.createDirectory(at:folder,withIntermediateDirectories:false)
        try input(folder,minutes)
        let menu = Menu()
        var loads = [Double](), opens = [Double](), full = [Double](), close = [Double]()
        for _ in 0..<5 {
            let begin = DispatchTime.now().uptimeNanoseconds
            let summary = try await menu.timeline(folder.path)!
            loads.append(elapsed(begin))
            precondition(summary.ticks?.count == minutes*300 && summary.soundMs?.count == minutes*30)
            autoreleasepool {
                let start = DispatchTime.now().uptimeNanoseconds
                let picker = RangePicker(summary)!
                picker.panel.contentView!.layoutSubtreeIfNeeded()
                opens.append(elapsed(start))
                let track = picker.track
                for (scale,iterations) in [(1,5),(minutes,25)] {
                    track.zoom(0,at:0)
                    track.zoom(CGFloat(scale),at:track.bounds.midX)
                    for i in 0..<iterations {
                        let t = DispatchTime.now().uptimeNanoseconds
                        track.zoom(i.isMultiple(of:2) ? 1.1 : 1/1.1,at:track.bounds.midX)
                        let ms = elapsed(t)
                        if scale == 1 { full.append(ms) } else { close.append(ms) }
                    }
                }
                picker.panel.close()
            }
        }
        for (step,times) in [("CLI + decode",loads),("window + layout",opens),("full zoom",full),("minute zoom",close)] {
            let values = times.sorted()
            print(minutes,"min",step,String(format:"median %.3f ms, max %.3f ms",values[values.count/2],values.last!))
        }
    }

    static func main() async throws {
        NSApplication.shared.setActivationPolicy(.accessory)
        let home = URL(fileURLWithPath:"target/review-"+UUID().uuidString).standardizedFileURL
        try FileManager.default.createDirectory(at:home,withIntermediateDirectories:false)
        defer { try? FileManager.default.removeItem(at:home) }
        setenv("SPKA_HOME",home.path,1)
        for minutes in [30,480] {
            try await measure(home.appendingPathComponent("input-\(minutes)"),minutes)
        }
    }
}
