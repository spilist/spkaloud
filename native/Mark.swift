import AppKit

enum Mark {
    static let size = CGSize(width:20,height:18)

    static func draw(_ c:CGContext, filled:Bool, level:Double = 1, color:CGColor) {
        c.saveGState()
        c.setFillColor(color)
        c.setStrokeColor(color)
        c.setLineJoin(.round)
        c.setLineCap(.round)
        c.setLineWidth(1.65)
        c.move(to:CGPoint(x:7.75,y:4))
        c.addLine(to:CGPoint(x:4.5,y:1.3))
        c.addLine(to:CGPoint(x:4.5,y:4.2))
        c.addCurve(to:CGPoint(x:1.4,y:8.6),control1:CGPoint(x:2.25,y:4.85),control2:CGPoint(x:1.4,y:6.3))
        c.addLine(to:CGPoint(x:1.4,y:12))
        c.addCurve(to:CGPoint(x:6.5,y:16.5),control1:CGPoint(x:1.4,y:15.15),control2:CGPoint(x:3.1,y:16.5))
        c.addLine(to:CGPoint(x:13.5,y:16.5))
        c.addCurve(to:CGPoint(x:18.6,y:12),control1:CGPoint(x:16.9,y:16.5),control2:CGPoint(x:18.6,y:15.15))
        c.addLine(to:CGPoint(x:18.6,y:8.5))
        c.addCurve(to:CGPoint(x:13.5,y:4),control1:CGPoint(x:18.6,y:5.5),control2:CGPoint(x:16.9,y:4))
        c.closePath()
        c.drawPath(using:filled ? .fillStroke : .stroke)
        if filled { c.setBlendMode(.clear) }
        c.setLineWidth(filled ? 2.05 : 1.7)
        for (i,base) in [0.15,1.55,3.0,1.1].enumerated() {
            let x = 5.35 + Double(i)*3.1
            let half = filled ? 0.1 + base * level : base
            c.move(to:CGPoint(x:x,y:10.25-half))
            c.addLine(to:CGPoint(x:x,y:10.25+half))
            c.strokePath()
        }
        c.restoreGState()
    }

    static func symbol(filled:Bool, level:Int = 8) -> NSImage {
        let image = NSImage(size:size,flipped:false) { _ in
            guard let c = NSGraphicsContext.current?.cgContext else { return false }
            draw(c,filled:filled,level:Double(level)/8,color:NSColor.black.cgColor)
            return true
        }
        image.isTemplate = true
        image.accessibilityDescription = "spkaloud"
        return image
    }

    static let idle = symbol(filled:false)
    static let recording = (0...8).map { symbol(filled:true,level:$0) }
}

@MainActor final class RecordingBadge: NSPanel {
    private let text = NSTextField(labelWithString:"")
    init() {
        super.init(contentRect:.zero,styleMask:[.borderless,.nonactivatingPanel],backing:.buffered,defer:false)
        collectionBehavior = [.canJoinAllSpaces,.fullScreenAuxiliary,.ignoresCycle]
        level = .statusBar
        hidesOnDeactivate = false
        ignoresMouseEvents = true
        animationBehavior = .none
        isOpaque = false
        backgroundColor = .clear
        let view = NSView()
        view.wantsLayer = true
        view.layer?.backgroundColor = NSColor.black.withAlphaComponent(0.78).cgColor
        view.layer?.cornerRadius = 12
        text.font = .monospacedDigitSystemFont(ofSize:12,weight:.medium)
        text.textColor = .white
        view.addSubview(text)
        contentView = view
    }

    func show(_ title:String, warning:String?, saved:Bool) {
        let pointer = NSEvent.mouseLocation
        guard let screen = NSScreen.screens.first(where:{ $0.frame.contains(pointer) }) ?? NSScreen.main else { return }
        let value = warning.map { "⚠ " + $0 } ?? ((saved ? "✓" : "●") + title)
        if text.stringValue != value {
            text.stringValue = value
            text.sizeToFit()
        }
        let size = NSSize(width:text.frame.width+22,height:26)
        let area = screen.frame.insetBy(dx:12,dy:12)
        let frame = NSRect(x:area.maxX-size.width,y:area.maxY-size.height,width:size.width,height:size.height)
        if self.frame != frame { setFrame(frame,display:true) }
        text.setFrameOrigin(NSPoint(x:11,y:round((size.height-text.frame.height)/2)))
        alphaValue = frame.insetBy(dx:-16,dy:-16).contains(pointer) ? 0.12 : 1
        if !isVisible { orderFrontRegardless() }
    }
}
