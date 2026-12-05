import AppKit

final class PhotoView: NSView {
    var image: CGImage? { didSet { needsDisplay = true } }

    override var preservesContentDuringLiveResize: Bool { false }

    override func setFrameSize(_ newSize: NSSize) {
        super.setFrameSize(newSize)
        needsDisplay = true
    }

    override func draw(_ dirtyRect: NSRect) {
        guard let image = image, !bounds.isEmpty,
              let context = NSGraphicsContext.current?.cgContext else { return }
        let width = CGFloat(image.width)
        let height = CGFloat(image.height)
        let scale = min(bounds.width / width, bounds.height / height)
        let size = CGSize(width: width * scale, height: height * scale)
        let target = CGRect(x: bounds.midX - size.width / 2, y: bounds.midY - size.height / 2,
                            width: size.width, height: size.height)
        context.interpolationQuality = .high
        let start = Diagnostics.now
        context.draw(image, in: target)
        let elapsed = Diagnostics.ms(since: start)
        if elapsed >= 80 {
            Diagnostics.shared.record("draw.slow ms=\(elapsed) preview=\(image.width)x\(image.height) view=\(Int(bounds.width))x\(Int(bounds.height))")
        }
    }
}
