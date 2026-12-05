import AppKit
import ImageIO
import UniformTypeIdentifiers

enum Images {
    static let types = CGImageSourceCopyTypeIdentifiers() as! [String]
    static let supported = Set(types)

    static let commonExtensions: Set<String> = ["jpg", "jpeg", "png", "gif", "heic", "heif", "tif", "tiff", "webp", "bmp", "avif"]

    static func accepts(_ url: URL) -> Bool {
        let ext = url.pathExtension.lowercased()
        if commonExtensions.contains(ext) { return true }
        guard let type = UTType(filenameExtension: ext) else { return false }
        return supported.contains(type.identifier)
    }

    static func collect(_ selections: [URL]) -> [URL] {
        let fm = FileManager.default
        var result = [URL]()
        var seen = Set<URL>()
        func append(_ url: URL) {
            guard accepts(url), seen.insert(url.standardizedFileURL).inserted else { return }
            result.append(url)
        }
        for url in selections {
            var directory: ObjCBool = false
            guard fm.fileExists(atPath: url.path, isDirectory: &directory) else { continue }
            if directory.boolValue {
                let children = (try? fm.contentsOfDirectory(at: url, includingPropertiesForKeys: [.isRegularFileKey], options: .skipsHiddenFiles)) ?? []
                for child in children.sorted(by: { $0.lastPathComponent.localizedStandardCompare($1.lastPathComponent) == .orderedAscending }) {
                    if (try? child.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile) == true { append(child) }
                }
            } else { append(url) }
        }
        return result
    }

    static func preview(_ url: URL, pixels: Int, viewport: CGSize? = nil, requestID: Int? = nil) -> CGImage? {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, [kCGImageSourceShouldCache: false] as CFDictionary) else { return nil }
        let props = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any]
        let width = props?[kCGImagePropertyPixelWidth] as? Int ?? 0
        let height = props?[kCGImagePropertyPixelHeight] as? Int ?? 0
        let orientation = props?[kCGImagePropertyOrientation] as? Int ?? 1
        var target = min(3072, max(1, pixels))
        if let view = viewport, width > 0, height > 0, view.width > 0, view.height > 0 {
            let rotated = (5...8).contains(orientation)
            let scale = min(view.width / CGFloat(rotated ? height : width), view.height / CGFloat(rotated ? width : height), 1)
            target = min(target, max(1, Int(ceil(CGFloat(max(width, height)) * scale))))
        }
        if let id = requestID {
            let bytes = (try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0
            let type = CGImageSourceGetType(source) as String? ?? "unknown"
            Diagnostics.shared.record("source id=\(id) type=\(type) bytes=\(bytes) pixels=\(width)x\(height) target=\(target)")
        }
        let options: [CFString: Any] = [kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true, kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceThumbnailMaxPixelSize: target]
        return CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
    }
}
