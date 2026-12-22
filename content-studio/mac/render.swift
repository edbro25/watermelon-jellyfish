// swift render.swift icon.svg outdir : writes the .iconset pictures
import AppKit
let a = CommandLine.arguments, img = NSImage(contentsOfFile: a[1])!
for p in [16, 32, 128, 256, 512] { for k in [1, 2] {
  let n = p * k, r = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: n, pixelsHigh: n, bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
  NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: r)
  img.draw(in: NSRect(x: 0, y: 0, width: n, height: n))
  try! r.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: "\(a[2])/icon_\(p)x\(p)\(k == 2 ? "@2x" : "").png"))
} }
