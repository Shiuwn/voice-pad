import Foundation
import CoreGraphics
import ImageIO
import UniformTypeIdentifiers
func render(_ n:Int,_ path:String) {
    let rgb=CGColorSpace(name:CGColorSpace.sRGB)!
    let c=CGContext(data:nil,width:n,height:n,bitsPerComponent:8,bytesPerRow:0,space:rgb,bitmapInfo:CGImageAlphaInfo.noneSkipLast.rawValue)!
    c.scaleBy(x:CGFloat(n)/1024,y:CGFloat(n)/1024)
    func color(_ r:CGFloat,_ g:CGFloat,_ b:CGFloat,_ a:CGFloat=1)->CGColor {CGColor(colorSpace:rgb,components:[r/255,g/255,b/255,a])!}
    c.drawLinearGradient(CGGradient(colorsSpace:rgb,colors:[color(49,171,255),color(47,96,249),color(77,42,199)] as CFArray,locations:[0,0.48,1])!,start:CGPoint(x:120,y:1024),end:CGPoint(x:910,y:0),options:[.drawsBeforeStartLocation,.drawsAfterEndLocation])
    c.setShadow(offset:CGSize(width:0,height:-16),blur:32,color:color(16,15,116,0.32))
    c.beginTransparencyLayer(auxiliaryInfo:nil)
    c.setLineCap(.round);c.setLineJoin(.round);c.setLineWidth(82)
    c.setStrokeColor(color(255,255,255))
    for (x,h) in [(199,96),(340,312),(481,510),(622,176)] {
        c.move(to:CGPoint(x:x,y:(x==622 ? 427:500)-h/2));c.addLine(to:CGPoint(x:x,y:(x==622 ? 427:500)+h/2));c.strokePath()
    }
    c.move(to:CGPoint(x:762,y:335));c.addLine(to:CGPoint(x:762,y:709));c.strokePath()
    c.move(to:CGPoint(x:653,y:625));c.addLine(to:CGPoint(x:762,y:734));c.addLine(to:CGPoint(x:871,y:625));c.strokePath()
    c.endTransparencyLayer()
    let dest=CGImageDestinationCreateWithURL(URL(fileURLWithPath:path) as CFURL,UTType.png.identifier as CFString,1,nil)!
    CGImageDestinationAddImage(dest,c.makeImage()!,nil);precondition(CGImageDestinationFinalize(dest))
}
render(1024,"ios/VibeKeyMobile/Assets.xcassets/AppIcon.appiconset/Icon.png")
render(192,"android/res/drawable-xxxhdpi/voicepad.png")
let input=CGImageSourceCreateWithURL(URL(fileURLWithPath:"ios/VibeKeyMobile/Assets.xcassets/AppIcon.appiconset/Icon.png") as CFURL,nil)!
let logo=CGImageSourceCreateImageAtIndex(input,0,nil)!
let mac=CGContext(data:nil,width:1024,height:1024,bitsPerComponent:8,bytesPerRow:0,space:CGColorSpace(name:CGColorSpace.sRGB)!,bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue)!
let tile=CGRect(x:96,y:96,width:832,height:832)
let outline=CGPath(roundedRect:tile,cornerWidth:184,cornerHeight:184,transform:nil)
mac.saveGState()
mac.setShadow(offset:CGSize(width:0,height:-16),blur:30,color:CGColor(gray:0,alpha:0.3))
mac.addPath(outline);mac.fillPath()
mac.restoreGState()
mac.addPath(outline);mac.clip();mac.draw(logo,in:tile)
let output=CGImageDestinationCreateWithURL(URL(fileURLWithPath:"artwork/mac.png") as CFURL,UTType.png.identifier as CFString,1,nil)!
CGImageDestinationAddImage(output,mac.makeImage()!,nil);precondition(CGImageDestinationFinalize(output))
