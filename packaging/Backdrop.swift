import AppKit

// Finder positions the draggable objects. This background contains no fake app or folder.
for scale in [1, 2] {
    let w=660, h=402
    let canvas=NSBitmapImageRep(bitmapDataPlanes:nil,pixelsWide:w*scale,pixelsHigh:h*scale,
        bitsPerSample:8,samplesPerPixel:4,hasAlpha:true,isPlanar:false,colorSpaceName:.deviceRGB,
        bytesPerRow:0,bitsPerPixel:0)!
    canvas.size=NSSize(width:w,height:h)
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current=NSGraphicsContext(bitmapImageRep:canvas)!
    func rgb(_ c:Int)->NSColor {
        NSColor(srgbRed:CGFloat((c>>16)&255)/255,green:CGFloat((c>>8)&255)/255,
                blue:CGFloat(c&255)/255,alpha:1)
    }
    let page=NSRect(x:0,y:0,width:w,height:h)
    NSGradient(colors:[rgb(0xe9f0ff),rgb(0xfafaff),rgb(0xedf9f9)])!.draw(in:page,angle:35)
    func center(_ text:String,_ y:CGFloat,_ size:CGFloat,_ weight:NSFont.Weight,_ color:Int) {
        let attr:[NSAttributedString.Key:Any]=[.font:NSFont.systemFont(ofSize:size,weight:weight),.foregroundColor:rgb(color)]
        let s=NSAttributedString(string:text,attributes:attr)
        let box=s.size()
        s.draw(at:NSPoint(x:((660-box.width)/2).rounded(),y:402-y-(box.height/2).rounded()))
    }
    center("SnipTouch",46,30,.bold,0x152450)
    center("把左侧的 App 拖到右侧的「应用程序」文件夹",88,16,.semibold,0x243569)
    center("Drag SnipTouch to Applications",110,13,.regular,0x586786)
    let arrow=NSBezierPath()
    arrow.move(to:NSPoint(x:293,y:201)); arrow.line(to:NSPoint(x:363,y:201))
    arrow.move(to:NSPoint(x:347,y:217)); arrow.line(to:NSPoint(x:363,y:201))
    arrow.line(to:NSPoint(x:347,y:185))
    arrow.lineWidth=5; arrow.lineCapStyle = .round; arrow.lineJoinStyle = .round
    rgb(0x455ceb).setStroke(); arrow.stroke()
    rgb(0xd9e1f3).setFill()
    NSRect(x:60,y:93,width:540,height:1).fill()
    center("需另装 Snipaste 并授权辅助功能   ·   Requires Snipaste and Accessibility access",337,13,.medium,0x2a3863)
    center("macOS 13+     /     Apple silicon + Intel     /     未公证预览版  ·  Unnotarized preview",365,12,.regular,0x506184)
    NSGraphicsContext.restoreGraphicsState()
    let file = scale==1 ? "build/Install.png" : "build/Install@2x.png"
    try canvas.representation(using:.png,properties:[:])!.write(to:URL(fileURLWithPath:file))
}
