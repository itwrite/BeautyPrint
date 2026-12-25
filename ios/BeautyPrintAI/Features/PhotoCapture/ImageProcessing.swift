import UIKit

enum ImageProcessing {
    /// Longest pixel side used for upload images.
    static let uploadMaxLongestSide: CGFloat = 2048
    /// Keep uploads safely below PHP's default 2 MB upload_max_filesize, including multipart overhead.
    static let uploadMaxBytes = 1_600_000

    /// Normalize orientation and downscale by pixel dimensions before saving a draft.
    static func normalizedJPEG(
        from image: UIImage,
        maxLongestSide: CGFloat = uploadMaxLongestSide,
        quality: CGFloat = 0.85
    ) -> Data? {
        uploadJPEG(from: image, maxLongestSide: maxLongestSide, startQuality: quality)
    }

    /// Re-encode image bytes immediately before upload.
    /// Handles drafts saved earlier at full camera resolution (for example 4608×6144).
    /// Returns the original data only when it cannot be decoded, so the server can reject it normally.
    static func uploadJPEG(from data: Data) -> Data {
        guard let image = UIImage(data: data) else { return data }
        guard let encoded = uploadJPEG(from: image) else { return data }
        return encoded
    }

    /// Render at scale 1 so output pixels equal the requested size, then step down
    /// dimensions and JPEG quality until the file is under `maxBytes`.
    static func uploadJPEG(
        from image: UIImage,
        maxLongestSide: CGFloat = uploadMaxLongestSide,
        maxBytes: Int = uploadMaxBytes,
        startQuality: CGFloat = 0.85
    ) -> Data? {
        let oriented = image.fixedOrientation()
        let sides: [CGFloat] = [maxLongestSide, 1600, 1280, 1024].filter { $0 <= maxLongestSide }
        let qualities: [CGFloat] = [startQuality, 0.75, 0.65, 0.55].map { min($0, startQuality) }

        var smallest: Data?
        for side in sides.isEmpty ? [maxLongestSide] : sides {
            let scaled = oriented.scaledToFitPixels(maxLongestSide: side)
            for quality in qualities {
                guard let data = scaled.jpegData(compressionQuality: quality) else { continue }
                if data.count <= maxBytes { return data }
                if smallest == nil || data.count < smallest!.count { smallest = data }
            }
        }
        return smallest
    }

    static func rotate(_ image: UIImage, degrees: CGFloat) -> UIImage {
        let radians = degrees * .pi / 180
        let source = image.pixelSize
        var newSize = CGRect(origin: .zero, size: source)
            .applying(CGAffineTransform(rotationAngle: radians))
            .integral.size
        newSize.width = abs(newSize.width)
        newSize.height = abs(newSize.height)

        let renderer = UIGraphicsImageRenderer(size: newSize, format: pixelFormat())
        return renderer.image { context in
            let ctx = context.cgContext
            ctx.translateBy(x: newSize.width / 2, y: newSize.height / 2)
            ctx.rotate(by: radians)
            image.draw(in: CGRect(
                x: -source.width / 2,
                y: -source.height / 2,
                width: source.width,
                height: source.height
            ))
        }
    }

    /// Crop using a normalized rect in the image's upright pixel space (origin top-left, 0...1).
    static func crop(_ image: UIImage, normalizedRect: CGRect) -> UIImage {
        let oriented = image.fixedOrientation()
        guard let cg = oriented.cgImage else { return oriented }

        let pixelW = CGFloat(cg.width)
        let pixelH = CGFloat(cg.height)
        let rect = CGRect(
            x: normalizedRect.origin.x * pixelW,
            y: normalizedRect.origin.y * pixelH,
            width: normalizedRect.size.width * pixelW,
            height: normalizedRect.size.height * pixelH
        ).integral.intersection(CGRect(x: 0, y: 0, width: pixelW, height: pixelH))

        guard rect.width > 1, rect.height > 1, let cropped = cg.cropping(to: rect) else {
            return oriented
        }
        return UIImage(cgImage: cropped, scale: 1, orientation: .up)
    }

    static func pixelFormat() -> UIGraphicsImageRendererFormat {
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 1
        format.opaque = true
        return format
    }
}

extension UIImage {
    /// Pixel dimensions after applying orientation. Falls back to point size × scale.
    var pixelSize: CGSize {
        if let cg = cgImage {
            let w = CGFloat(cg.width)
            let h = CGFloat(cg.height)
            switch imageOrientation {
            case .left, .leftMirrored, .right, .rightMirrored:
                return CGSize(width: h, height: w)
            default:
                return CGSize(width: w, height: h)
            }
        }
        return CGSize(width: size.width * scale, height: size.height * scale)
    }

    /// Bake orientation into pixels. Output is scale 1, so pixels are not multiplied by the screen scale.
    func fixedOrientation() -> UIImage {
        if imageOrientation == .up, let cg = cgImage {
            return scale == 1 ? self : UIImage(cgImage: cg, scale: 1, orientation: .up)
        }
        let target = pixelSize
        guard target.width >= 1, target.height >= 1 else { return self }
        let renderer = UIGraphicsImageRenderer(size: target, format: ImageProcessing.pixelFormat())
        return renderer.image { _ in
            draw(in: CGRect(origin: .zero, size: target))
        }
    }

    /// Downscale so the longest pixel side is at most `maxLongestSide`. Output scale is 1.
    func scaledToFitPixels(maxLongestSide: CGFloat) -> UIImage {
        let pixels = pixelSize
        let longest = max(pixels.width, pixels.height)
        guard longest > 0 else { return self }
        if longest <= maxLongestSide, imageOrientation == .up, scale == 1, cgImage != nil {
            return self
        }
        let factor = min(1, maxLongestSide / longest)
        let newSize = CGSize(
            width: max(1, (pixels.width * factor).rounded()),
            height: max(1, (pixels.height * factor).rounded())
        )
        let renderer = UIGraphicsImageRenderer(size: newSize, format: ImageProcessing.pixelFormat())
        return renderer.image { _ in
            draw(in: CGRect(origin: .zero, size: newSize))
        }
    }
}
