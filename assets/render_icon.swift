// Render an SVG to a PNG at an exact pixel size using AppKit (no external
// rasterizer required). Usage: swift render_icon.swift <in.svg> <out.png> <px>
import AppKit

let a = CommandLine.arguments
guard a.count == 4, let px = Int(a[3]) else {
    FileHandle.standardError.write("usage: render_icon.swift <in.svg> <out.png> <px>\n".data(using: .utf8)!)
    exit(2)
}
guard let img = NSImage(contentsOf: URL(fileURLWithPath: a[1])) else {
    FileHandle.standardError.write("cannot load \(a[1])\n".data(using: .utf8)!); exit(1)
}
let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: px, pixelsHigh: px,
    bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
    colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
rep.size = NSSize(width: px, height: px)
NSGraphicsContext.saveGraphicsState()
let ctx = NSGraphicsContext(bitmapImageRep: rep)!
ctx.imageInterpolation = .high
NSGraphicsContext.current = ctx
img.draw(in: NSRect(x: 0, y: 0, width: px, height: px))
NSGraphicsContext.restoreGraphicsState()
try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: a[2]))
