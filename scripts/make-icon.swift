// Draws the icon of pkg/app/icon/hades.svg as the Mac's .icns, the .png for Linux and the
// Windows .ico. Usage: swift scripts/make-icon.swift, from the repository's folder.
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

// Windows reads each picture of an .ico at the size it asks for. Every picture is a PNG here.
let icoSides = [16, 24, 32, 48, 64, 128, 256]
let frames = icoSides.map { png($0) }
var ico = Data()
func put16(_ value: UInt16) {
    ico.append(UInt8(value & 0xff))
    ico.append(UInt8((value >> 8) & 0xff))
}
func put32(_ value: UInt32) {
    put16(UInt16(value & 0xffff))
    put16(UInt16((value >> 16) & 0xffff))
}
put16(0)
put16(1)
put16(UInt16(frames.count))
var at = 6 + 16 * frames.count
for (index, side) in icoSides.enumerated() {
    ico.append(UInt8(side == 256 ? 0 : side))
    ico.append(UInt8(side == 256 ? 0 : side))
    ico.append(0)
    ico.append(0)
    put16(1)
    put16(32)
    put32(UInt32(frames[index].count))
    put32(UInt32(at))
    at += frames[index].count
}
for frame in frames { ico.append(frame) }
try ico.write(to: URL(fileURLWithPath: "\(folder)/hades.ico"))
exit(tool.terminationStatus)
