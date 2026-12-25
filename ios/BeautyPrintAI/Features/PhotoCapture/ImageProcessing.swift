import UIKit

enum ImageProcessing {
    /// Normalize orientation and optionally downscale longest side before upload.
    static func normalizedJPEG(
        from image: UIImage,
        maxLongestSide: CGFloat = 2048,
        quality: CGFloat = 0.85
    ) -> Data? {
        let oriented = image.fixedOrientation()
        let scaled = oriented.scaledToFit(maxLongestSide: maxLongestSide)
        return scaled.jpegData(compressionQuality: quality)
    }

    static func rotate(_ image: UIImage, degrees: CGFloat) -> UIImage {
        let radians = degrees * .pi / 180
        var newSize = CGRect(origin: .zero, size: image.size)
            .applying(CGAffineTransform(rotationAngle: radians))
            .integral.size
        newSize.width = abs(newSize.width)
        newSize.height = abs(newSize.height)

        let renderer = UIGraphicsImageRenderer(size: newSize)
        return renderer.image { context in
            let ctx = context.cgContext
            ctx.translateBy(x: newSize.width / 2, y: newSize.height / 2)
            ctx.rotate(by: radians)
            image.draw(in: CGRect(
                x: -image.size.width / 2,
                y: -image.size.height / 2,
                width: image.size.width,
                height: image.size.height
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
}

extension UIImage {
    func fixedOrientation() -> UIImage {
        if imageOrientation == .up, let _ = cgImage { return self }
        let renderer = UIGraphicsImageRenderer(size: size)
        return renderer.image { _ in
            draw(in: CGRect(origin: .zero, size: size))
        }
    }

    func scaledToFit(maxLongestSide: CGFloat) -> UIImage {
        let longest = max(size.width, size.height)
        guard longest > maxLongestSide, longest > 0 else { return self }
        let scale = maxLongestSide / longest
        let newSize = CGSize(width: size.width * scale, height: size.height * scale)
        let renderer = UIGraphicsImageRenderer(size: newSize)
        return renderer.image { _ in
            draw(in: CGRect(origin: .zero, size: newSize))
        }
    }
}
