import AppKit

enum Mark {
    static let size = CGSize(width:20,height:18)

    static func draw(_ c:CGContext, filled:Bool, phase:Double = 0, color:CGColor) {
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
            let t = phase*2*Double.pi - Double(i)*1.45
            let h = filled ? base + (1.7 - base) * (1 - cos(phase*2*Double.pi)) * 0.5 + 1.5 * sin(t) * sin(phase*Double.pi) : base
            let half = max(0.1,min(h,3.25))
            c.move(to:CGPoint(x:x,y:10.25-half))
            c.addLine(to:CGPoint(x:x,y:10.25+half))
            c.strokePath()
        }
        c.restoreGState()
    }

    static func symbol(filled:Bool, frame:Int = 0) -> NSImage {
        let image = NSImage(size:size,flipped:false) { _ in
            guard let c = NSGraphicsContext.current?.cgContext else { return false }
            draw(c,filled:filled,phase:Double(frame)/16,color:NSColor.black.cgColor)
            return true
        }
        image.isTemplate = true
        image.accessibilityDescription = "spkaloud"
        return image
    }

    static let confirmed: NSImage = {
        let image = NSImage(size:size,flipped:false) { _ in
            guard let c = NSGraphicsContext.current?.cgContext else { return false }
            c.setStrokeColor(NSColor.black.cgColor)
            c.setLineCap(.round)
            c.setLineJoin(.round)
            c.setLineWidth(2.4)
            c.move(to:CGPoint(x:3,y:9))
            c.addLine(to:CGPoint(x:8,y:4))
            c.addLine(to:CGPoint(x:17,y:14))
            c.strokePath()
            return true
        }
        image.isTemplate = true
        return image
    }()

    static let idle = symbol(filled:false)
    static let recording = (0..<16).map { symbol(filled:true,frame:$0) }
}
