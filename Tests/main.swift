import AppKit
import ImageIO

let fixtures = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
try FileManager.default.createDirectory(at: fixtures, withIntermediateDirectories: true)
defer { try? FileManager.default.removeItem(at: fixtures) }
let first = fixtures.appendingPathComponent("Photo 2.png")
let second = fixtures.appendingPathComponent("Photo 10.png")
let source = CGContext(data: nil, width: 4000, height: 2000, bitsPerComponent: 8, bytesPerRow: 0,
                       space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
let destination = CGImageDestinationCreateWithURL(first as CFURL, "public.png" as CFString, 1, nil)!
CGImageDestinationAddImage(destination, source.makeImage()!, nil)
precondition(CGImageDestinationFinalize(destination))
try FileManager.default.copyItem(at: first, to: second)
try Data().write(to: fixtures.appendingPathComponent("notes.txt"))
precondition(Images.collect([fixtures, first]).map { $0.lastPathComponent } == [first, second].map { $0.lastPathComponent })
let preview = Images.preview(first, pixels: 5000)!
precondition(preview.width == 3072 && preview.height == 1536)
let small = Images.preview(second, pixels: 800)!
precondition(small.width == 800 && small.height == 400)
let fitted = Images.preview(first, pixels: 1800, viewport: CGSize(width: 300, height: 1800))!
precondition(fitted.width == 300 && fitted.height == 150)
let logs = fixtures.appendingPathComponent("logs")
let diagnostic = Diagnostics(directory: logs, limit: 512)
for i in 1...40 { diagnostic.record("test.event entry=\(i)") }
diagnostic.flush()
let current = try String(contentsOf: logs.appendingPathComponent("Piccolo.log"))
precondition(current.contains("entry=40\n") && current.utf8.count <= 512)
let previous = try String(contentsOf: logs.appendingPathComponent("Piccolo.previous.log"))
precondition(!previous.isEmpty && previous.utf8.count <= 512)
let corrupt = fixtures.appendingPathComponent("broken.png")
try Data("invalid".utf8).write(to: corrupt)
precondition(Images.preview(corrupt, pixels: 500) == nil)
print("Verified folder sorting, filtering, deduplication, preview sizing and corrupt-image handling.")
let view = PhotoView()
for (w, h) in [(120, 180), (180, 120), (480, 60), (60, 480), (300, 300)] {
    let source = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
    source.setFillColor(NSColor.white.cgColor)
    source.fill(CGRect(x: 0, y: 0, width: w, height: h))
    source.setFillColor(NSColor.black.cgColor)
    source.fill(CGRect(x: w / 10, y: h / 10, width: 8 * w / 10, height: 8 * h / 10))
    view.image = source.makeImage()!
    for (vw, vh) in [(800, 600), (1440, 838), (540, 238), (700, 900)] {
        view.setFrameSize(NSSize(width: vw, height: vh))
        let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: vw, pixelsHigh: vh, bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
        view.draw(view.bounds)
        NSGraphicsContext.restoreGraphicsState()
        let ratio = min(Double(vw)/Double(w), Double(vh)/Double(h))
        let x = Int((Double(vw)-ratio*Double(w))/2)
        let y = Int((Double(vh)-ratio*Double(h))/2)
        for px in [x+2, vw-x-3] {
            for py in [y+2, vh-y-3] {
                let color = bitmap.colorAt(x: px, y: py)!
                precondition(color.alphaComponent > 0.95 && color.redComponent > 0.95)
            }
        }
        if x > 2 { precondition(bitmap.colorAt(x: x-2, y: vh/2)!.alphaComponent == 0) }
        if y > 2 { precondition(bitmap.colorAt(x: vw/2, y: y-2)!.alphaComponent == 0) }
    }
}
print("Verified all four corners and margins across 20 renders.")
