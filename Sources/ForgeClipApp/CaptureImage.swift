import AppKit
import CoreText
import ImageIO
import UniformTypeIdentifiers

// Screens and annotations use local, bottom-left points. Only CGImage crops use top-left pixels.
enum CaptureGeometry {
    static func box(_ a: CGPoint, _ b: CGPoint) -> CGRect {
        CGRect(x: min(a.x, b.x), y: min(a.y, b.y), width: abs(a.x - b.x), height: abs(a.y - b.y))
    }

    static func moved(_ rect: CGRect, dx: CGFloat, dy: CGFloat, inside bounds: CGRect) -> CGRect {
        var result = rect
        result.origin.x = max(bounds.minX, min(bounds.maxX - rect.width, rect.minX + dx))
        result.origin.y = max(bounds.minY, min(bounds.maxY - rect.height, rect.minY + dy))
        return result
    }

    static func pixels(_ rect: CGRect, in size: CGSize, image: CGImage) -> CGRect {
        let sx = CGFloat(image.width) / size.width
        let sy = CGFloat(image.height) / size.height
        let left = (rect.minX * sx).rounded()
        let bottom = (rect.minY * sy).rounded()
        return CGRect(
            x: left, y: CGFloat(image.height) - (rect.maxY * sy).rounded(),
            width: (rect.maxX * sx).rounded() - left,
            height: (rect.maxY * sy).rounded() - bottom
        )
        .intersection(CGRect(x: 0, y: 0, width: image.width, height: image.height))
    }

    static func snapped(_ point: CGPoint, scale: CGFloat) -> CGPoint {
        CGPoint(x: (point.x * scale).rounded() / scale, y: (point.y * scale).rounded() / scale)
    }
}

enum CaptureTool: String, CaseIterable, Sendable {
    case select = "选区"
    case rectangle = "矩形"
    case ellipse = "椭圆"
    case line = "直线"
    case arrow = "箭头"
    case redact = "遮盖"
    case mosaic = "马赛克"
    case text = "文字"

    var shortcut: String {
        switch self {
        case .select: "V"
        case .rectangle: "1"
        case .ellipse: "2"
        case .line: "3"
        case .arrow: "4"
        case .mosaic: "6"
        case .redact: "5"
        case .text: "7"
        }
    }
}

struct CaptureMark: Sendable {
    var tool: CaptureTool
    var start: CGPoint
    var end: CGPoint
    var color: CGColor = CGColor(srgbRed: 1, green: 0.22, blue: 0.16, alpha: 1)
    var width: CGFloat = 3
    var text = ""
    var tile: CGImage?
    var rect: CGRect { CaptureGeometry.box(start, end) }

    func draw(_ c: CGContext) {
        c.saveGState()
        defer { c.restoreGState() }
        c.setStrokeColor(color)
        c.setFillColor(color)
        c.setLineWidth(width)
        c.setLineJoin(.round)
        c.setLineCap(.round)
        switch tool {
        case .rectangle: c.stroke(rect)
        case .ellipse: c.strokeEllipse(in: rect)
        case .arrow, .line:
            c.move(to: start)
            c.addLine(to: end)
            c.strokePath()
            if tool == .arrow {
                let angle = atan2(end.y - start.y, end.x - start.x)
                let length = min(6 * width, hypot(end.y - start.y, end.x - start.x) * 0.6)
                c.move(to: end)
                for delta in [-0.47, 0.47] {
                    c.addLine(
                        to: CGPoint(x: end.x - length * cos(angle + delta), y: end.y - length * sin(angle + delta)))
                }
                c.closePath()
                c.fillPath()
            }
        case .redact, .mosaic:
            c.setShouldAntialias(false)
            c.setFillColor(CGColor(gray: 0.08, alpha: 1))
            c.fill(rect)
            if let tile, tool == .mosaic {
                c.interpolationQuality = .none
                c.draw(tile, in: rect)
            }
        case .text:
            let font = CTFontCreateWithName("Helvetica-Bold" as CFString, 12 + width * 3, nil)
            let line = CTLineCreateWithAttributedString(
                NSAttributedString(
                    string: text,
                    attributes: [
                        NSAttributedString.Key(kCTFontAttributeName as String): font,
                        NSAttributedString.Key(kCTForegroundColorAttributeName as String): color,
                    ]))
            c.textMatrix = .identity
            c.textPosition = start
            CTLineDraw(line, c)
        case .select: break
        }
    }
}

struct CaptureFrame: Sendable {
    let image: CGImage
    let size: CGSize
    var origin: CGPoint = .zero
    var scale: CGFloat { CGFloat(image.width) / size.width }
    var bounds: CGRect { CGRect(origin: origin, size: size) }

    func crop(_ rect: CGRect) -> CGImage? {
        let local = rect.offsetBy(dx: -origin.x, dy: -origin.y)
        let area = CaptureGeometry.pixels(local, in: size, image: image)
        guard !area.isEmpty else { return nil }
        if area.width == CGFloat(image.width), area.height == CGFloat(image.height) { return image }
        return image.cropping(to: area)
    }

    static func bitmap(_ w: Int, _ h: Int) -> CGContext? {
        guard w > 0, h > 0, w <= 100_000_000 / h else { return nil }
        return CGContext(
            data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpace(name: CGColorSpace.sRGB)!,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
    }

    func mosaic(_ rect: CGRect, block: CGFloat) -> CGImage? {
        guard let sub = crop(rect),
            let c = Self.bitmap(max(1, Int(rect.width / block)), max(1, Int(rect.height / block)))
        else { return nil }
        c.interpolationQuality = .medium
        c.draw(sub, in: CGRect(x: 0, y: 0, width: c.width, height: c.height))
        return c.makeImage()
    }

    // Flatten into a fresh buffer for annotations and long-lived pins. A cropped CGImage
    // alone can retain the backing store of the entire display.
    func render(_ rect: CGRect, marks: [CaptureMark], detach: Bool = false) -> CGImage? {
        guard let sub = crop(rect) else { return nil }
        if marks.isEmpty && !detach { return sub }
        guard let c = Self.bitmap(sub.width, sub.height) else { return nil }
        c.draw(sub, in: CGRect(x: 0, y: 0, width: sub.width, height: sub.height))
        c.scaleBy(x: CGFloat(sub.width) / rect.width, y: CGFloat(sub.height) / rect.height)
        c.translateBy(x: -rect.minX, y: -rect.minY)
        for mark in marks { mark.draw(c) }
        // Later pixelation must never reveal an earlier solid privacy mask.
        for mask in marks where mask.tool == .redact { mask.draw(c) }
        return c.makeImage()
    }
}

enum CaptureCodec {
    static func encode(_ image: CGImage, format: String = "png", quality: Double = 0.9) -> Data? {
        let type: UTType = format == "jpg" ? .jpeg : format == "tiff" ? .tiff : .png
        let data = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(data, type.identifier as CFString, 1, nil) else {
            return nil
        }
        var options: [CFString: Any] = [:]
        if type == .jpeg { options[kCGImageDestinationLossyCompressionQuality] = quality }
        // A single vertical predictor avoids adaptive filter selection on every
        // scanline. Screenshot pixels stay lossless, including the alpha channel.
        if type == .png {
            options[kCGImagePropertyPNGDictionary] = [kCGImagePropertyPNGCompressionFilter: IMAGEIO_PNG_FILTER_UP]
        }
        CGImageDestinationAddImage(destination, image, options as CFDictionary)
        guard CGImageDestinationFinalize(destination) else { return nil }
        return data as Data
    }

    static func load(_ url: URL, thumbnail: Int? = nil) -> CGImage? {
        guard
            let source = CGImageSourceCreateWithURL(
                url as CFURL, [kCGImageSourceShouldCache: false] as CFDictionary)
        else { return nil }
        if let thumbnail {
            return CGImageSourceCreateThumbnailAtIndex(
                source, 0,
                [
                    kCGImageSourceCreateThumbnailFromImageAlways: true,
                    kCGImageSourceThumbnailMaxPixelSize: thumbnail,
                    kCGImageSourceCreateThumbnailWithTransform: true,
                    kCGImageSourceShouldCacheImmediately: true,
                ] as CFDictionary)
        }
        return CGImageSourceCreateImageAtIndex(
            source, 0, [kCGImageSourceShouldCacheImmediately: true] as CFDictionary)
    }
}
