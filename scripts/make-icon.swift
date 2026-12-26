// Draws the icon of pkg/app/icon/hades.svg as the Mac's .icns and as the .png for Linux.
// Usage: swift scripts/make-icon.swift, from the repository's folder.
import AppKit

let folder = "pkg/app/icon"
guard let picture = NSImage(contentsOfFile: "\(folder)/hades.svg") else { fatalError("no \(folder)/hades.svg here") }

func png(_ side: Int) -> Data {
    let map = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: side, pixelsHigh: side, bitsPerSample: 8, samplesPerPixel: 4,
                               hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: map)
    NSGraphicsContext.current!.imageInterpolation = .high
    picture.draw(in: NSRect(x: 0, y: 0, width: side, height: side))
    NSGraphicsContext.restoreGraphicsState()
    return map.representation(using: .png, properties: [:])!
}

let set = FileManager.default.temporaryDirectory.appendingPathComponent("hades-\(getpid()).iconset")
try FileManager.default.createDirectory(at: set, withIntermediateDirectories: true)
for side in [16, 32, 128, 256, 512] {
    try png(side).write(to: set.appendingPathComponent("icon_\(side)x\(side).png"))
    try png(side * 2).write(to: set.appendingPathComponent("icon_\(side)x\(side)@2x.png"))
}
let tool = Process()
tool.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
tool.arguments = ["-c", "icns", set.path, "-o", "\(folder)/hades.icns"]
try tool.run()
tool.waitUntilExit()
try FileManager.default.removeItem(at: set)
try png(512).write(to: URL(fileURLWithPath: "\(folder)/hades-512.png"))
exit(tool.terminationStatus)
