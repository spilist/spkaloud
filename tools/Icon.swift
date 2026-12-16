import AppKit

@main struct Icon {
    static func main() throws {
        let directory = URL(fileURLWithPath:CommandLine.arguments[1])
        for side in [16,32,128,256,512] {
            for scale in 1...2 {
                let px = side*scale
                let space = CGColorSpace(name:CGColorSpace.sRGB)!
                let c = CGContext(data:nil,width:px,height:px,bitsPerComponent:8,bytesPerRow:0,space:space,bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue)!
                let factor = CGFloat(px)/1024
                c.scaleBy(x:factor,y:factor)
                let shape = CGPath(roundedRect:CGRect(x:100,y:100,width:824,height:824),cornerWidth:192,cornerHeight:192,transform:nil)
                c.saveGState()
                c.setShadow(offset:CGSize(width:0,height:-12),blur:20,color:NSColor.black.withAlphaComponent(0.25).cgColor)
                c.addPath(shape)
                c.fillPath()
                c.restoreGState()
                c.addPath(shape)
                c.clip()
                c.saveGState()
                c.scaleBy(x:1/factor,y:1/factor)
                for row in 0..<px {
                    let t = CGFloat(row) / CGFloat(px - 1)
                    let low = min(1,2*t)
                    let high = max(0,2*t-1)
                    c.setFillColor(red:(206+49*low)/255,green:(22+58*low+66*high)/255,blue:(75-17*low+15*high)/255,alpha:1)
                    c.fill(CGRect(x:0,y:row,width:px,height:1))
                }
                c.restoreGState()
                c.setStrokeColor(NSColor.white.withAlphaComponent(0.24).cgColor)
                c.setLineWidth(9)
                c.addPath(shape)
                c.strokePath()
                c.translateBy(x:212,y:228)
                c.scaleBy(x:30,y:30)
                c.beginTransparencyLayer(auxiliaryInfo:nil)
                Mark.draw(c,filled:true,color:NSColor.white.cgColor)
                c.endTransparencyLayer()
                let image = NSBitmapImageRep(cgImage:c.makeImage()!)
                let suffix = scale == 1 ? "" : "@2x"
                let name = "icon_\(side)x\(side)\(suffix).png"
                try image.representation(using:.png,properties:[:])!.write(to:directory.appendingPathComponent(name))
            }
        }
    }
}
