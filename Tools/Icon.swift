import CoreGraphics
import Foundation
import ImageIO

let path = URL(fileURLWithPath:".build/Branch.iconset")
try FileManager.default.createDirectory(at:path,withIntermediateDirectories:true)
for size in [16,32,128,256,512] {
    for multiplier in 1...2 {
        let pixels = size * multiplier
        let c = CGContext(data:nil,width:pixels,height:pixels,bitsPerComponent:8,bytesPerRow:0,space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue)!
        c.scaleBy(x:CGFloat(pixels)/100,y:CGFloat(pixels)/100)
        c.addPath(CGPath(roundedRect:CGRect(x:7,y:7,width:86,height:86),cornerWidth:21,cornerHeight:21,transform:nil))
        c.setFillColor(CGColor(red:0.13,green:0.34,blue:0.27,alpha:1))
        c.fillPath()
        c.setStrokeColor(CGColor(gray:0.96,alpha:1))
        c.setLineWidth(5)
        c.move(to:CGPoint(x:35,y:28))
        c.addLine(to:CGPoint(x:35,y:72))
        c.move(to:CGPoint(x:35,y:43))
        c.addCurve(to:CGPoint(x:67,y:68),control1:CGPoint(x:53,y:43),control2:CGPoint(x:67,y:50))
        c.strokePath()
        c.setFillColor(CGColor(red:0.83,green:0.95,blue:0.72,alpha:1))
        for (x,y) in [(35,28),(35,72),(67,68)] {
            c.fillEllipse(in:CGRect(x:x-7,y:y-7,width:14,height:14))
        }
        let suffix = multiplier==1 ? "" : "@2x"
        let file = path.appendingPathComponent("icon_\(size)x\(size)\(suffix).png")
        let dest = CGImageDestinationCreateWithURL(file as CFURL,"public.png" as CFString,1,nil)!
        CGImageDestinationAddImage(dest,c.makeImage()!,nil)
        precondition(CGImageDestinationFinalize(dest))
    }
}
func chunk(_ label:String,_ payload:Data) -> Data {
    var length = UInt32(payload.count+8).bigEndian
    return Data(label.utf8) + withUnsafeBytes(of:&length){Data($0)} + payload
}
var icons = Data()
for (i,size) in [16,32,128,256,512].enumerated() {
    for high in [false,true] {
        let key = (high ? ["ic11","ic12","ic13","ic14","ic10"] : ["icp4","icp5","ic07","ic08","ic09"])[i]
        let name = "icon_\(size)x\(size)" + (high ? "@2x" : "") + ".png"
        icons += chunk(key,try Data(contentsOf:path.appendingPathComponent(name)))
    }
}
try chunk("icns",icons).write(to:URL(fileURLWithPath:".build/Branch.icns"))
