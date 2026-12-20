import AppKit

@main @MainActor struct RenderControls {
    static func main() {
        let app = NSApplication.shared
        app.setActivationPolicy(.prohibited)
        app.appearance = NSAppearance(named:.aqua)
        Task {
            do {
                try await render()
                exit(0)
            } catch {
                fputs("\(error)\n",stderr)
                exit(1)
            }
        }
        app.run()
    }

    static func render() async throws {
        let summary = try Response.read(.standardInput)
        guard summary.durationMs == 5000, let picker = RangePicker(summary) else { throw Failure("Expected the five-second example") }
        picker.track.select(900,-1)
        picker.track.select(3600,1)
        picker.track.sound.record(900..<2000)
        picker.track.select(2000)
        picker.panel.setFrameOrigin(NSPoint(x:-13000,y:-10000))
        let render = Task { @MainActor in
            defer { picker.panel.performClose(nil) }
            let view = picker.panel.contentView!
            let rows = view.subviews.compactMap { $0 as? NSStackView }
            let buttons = rows.flatMap(\.arrangedSubviews).compactMap { $0 as? NSButton }
            guard let play = buttons
                .first(where:{ $0.action == NSSelectorFromString("playRemaining") }) else { throw Failure("Missing playback control") }
            for _ in 0..<300 where !play.isEnabled { try await Task.sleep(for:.milliseconds(20)) }
            guard play.isEnabled, picker.track.cursor == 2000, picker.track.selection == 900..<3600 else {
                throw Failure("Unexpected preview state")
            }
            let language = Bundle.main.preferredLocalizations.first!
            guard language == CommandLine.arguments[1] else { throw Failure("Unexpected locale \(language)") }
            let directory = URL(fileURLWithPath:CommandLine.arguments[2])
            let area = NSRect(x:0,y:0,width:view.bounds.width,height:picker.picture.frame.minY)
            @MainActor func snapshot(_ name:String,focus:NSView? = nil) throws {
                view.layoutSubtreeIfNeeded()
                let file = directory.appendingPathComponent("\(name)-\(language).png")
                try pixels(view,area,focus:focus.map { $0.convert($0.bounds,to:view) }).write(to:file)
            }
            try snapshot("controls")
            picker.track.select(1958)
            try snapshot("action")
            picker.track.select(2058)
            try snapshot("next")
            picker.track.select(2000)
            guard let silent = picker.type.itemArray.first(where:{ $0.representedObject as? String == "silent" }) else {
                throw Failure("Missing silent video option")
            }
            try snapshot("choose",focus:picker.type)
            picker.type.select(silent)
            picker.type.sendAction(picker.type.action,to:picker.type.target)
            guard !play.isEnabled else { throw Failure("Silent video still has sound enabled") }
            try snapshot("silent",focus:picker.type)
            guard let save = buttons
                .first(where:{ $0.action == NSSelectorFromString("saveOffer") }) else { throw Failure("Missing save control") }
            try snapshot("save",focus:save)
        }
        _ = await picker.choose()
        try await render.value
    }

    static func pixels(_ view:NSView,_ area:NSRect,focus:NSRect?) throws -> Data {
        guard let image = NSBitmapImageRep(bitmapDataPlanes:nil,pixelsWide:Int(area.width)*2,pixelsHigh:Int(area.height)*2,
            bitsPerSample:8,samplesPerPixel:4,hasAlpha:true,isPlanar:false,colorSpaceName:.deviceRGB,bytesPerRow:0,bitsPerPixel:0),
            let context = NSGraphicsContext(bitmapImageRep:image) else { throw Failure("Cannot draw controls") }
        NSGraphicsContext.saveGraphicsState()
        defer { NSGraphicsContext.restoreGraphicsState() }
        NSGraphicsContext.current = context
        context.cgContext.scaleBy(x:2,y:2)
        NSColor.windowBackgroundColor.setFill()
        area.fill()
        view.displayIgnoringOpacity(area,in:context)
        if let focus {
            let highlight = NSBezierPath(roundedRect:focus.insetBy(dx:-1,dy:-1),xRadius:7,yRadius:7)
            highlight.lineWidth = 2
            NSColor.controlAccentColor.setStroke()
            highlight.stroke()
        }
        guard let data = image.representation(using:.png,properties:[:]) else { throw Failure("Cannot encode controls") }
        return data
    }
}
