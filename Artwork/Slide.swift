import AppKit

// The same slide artwork is used in the Dock and in the empty viewer.
func slideArt(in rect: NSRect) {
    NSGraphicsContext.saveGraphicsState()
    defer { NSGraphicsContext.restoreGraphicsState() }
    let transform = NSAffineTransform()
    transform.translateX(by: rect.minX, yBy: rect.minY)
    transform.scaleX(by: rect.width / 128, yBy: rect.height / 128)
    transform.concat()
    func color(_ red: CGFloat, _ green: CGFloat, _ blue: CGFloat) -> NSColor {
        NSColor(srgbRed: red / 255, green: green / 255, blue: blue / 255, alpha: 1)
    }
    let frame = NSBezierPath(roundedRect: NSRect(x: 10, y: 10, width: 108, height: 108), xRadius: 24, yRadius: 24)
    NSGradient(starting: color(253, 239, 208), ending: color(183, 166, 129))?.draw(in: frame, angle: -60)
    let aperture = NSBezierPath(roundedRect: NSRect(x: 19, y: 30, width: 90, height: 78), xRadius: 16, yRadius: 16)
    NSGraphicsContext.saveGraphicsState()
    aperture.addClip()
    NSGradient(starting: color(45, 93, 105), ending: color(166, 208, 181))?.draw(in: aperture, angle: -90)
    color(255, 216, 139).setFill()
    NSBezierPath(ovalIn: NSRect(x: 69, y: 74, width: 24, height: 24)).fill()
    func ridge(_ points: [(CGFloat, CGFloat)], _ ink: NSColor) {
        let path = NSBezierPath()
        path.move(to: NSPoint(x: 12, y: 20))
        for (x, y) in points { path.line(to: NSPoint(x: x, y: y)) }
        path.line(to: NSPoint(x: 116, y: 20))
        path.close()
        ink.setFill()
        path.fill()
    }
    ridge([(12, 59), (43, 85), (65, 66), (77, 75), (116, 44)], color(60, 122, 116))
    ridge([(12, 43), (46, 64), (59, 54), (78, 68), (116, 42)], color(32, 82, 84))
    ridge([(12, 38), (40, 44), (65, 38), (97, 57), (116, 52)], color(20, 54, 59))
    NSGraphicsContext.restoreGraphicsState()
    color(90, 86, 68).setFill()
    NSBezierPath(roundedRect: NSRect(x: 24, y: 18, width: 19, height: 3), xRadius: 1.5, yRadius: 1.5).fill()
    NSBezierPath(ovalIn: NSRect(x: 99, y: 17, width: 5, height: 5)).fill()
}

final class SlideMark: NSView {
    override func draw(_ dirtyRect: NSRect) { slideArt(in: bounds) }
}
