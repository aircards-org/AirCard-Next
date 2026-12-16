import UIKit
import CoreGraphics

enum ImageNormalizer {
    static func normalized(
        _ image: UIImage,
        target: CGSize
    ) -> UIImage {
        guard let outputSize = validatedSize(target),
              image.size.width.isFinite,
              image.size.height.isFinite,
              image.size.width > 0,
              image.size.height > 0 else {
            return UIImage()
        }

        let sourceSize = image.size
        let scale = max(
            outputSize.width / sourceSize.width,
            outputSize.height / sourceSize.height
        )

        let scaledSize = CGSize(
            width: sourceSize.width * scale,
            height: sourceSize.height * scale
        )

        guard scaledSize.width.isFinite,
              scaledSize.height.isFinite else {
            return UIImage()
        }

        let drawRect = CGRect(
            x: (outputSize.width - scaledSize.width) / 2,
            y: (outputSize.height - scaledSize.height) / 2,
            width: scaledSize.width,
            height: scaledSize.height
        )

        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = false
        format.preferredRange = .standard

        let renderer = UIGraphicsImageRenderer(
            size: outputSize,
            format: format
        )

        let rendered = renderer.image { context in
            context.cgContext.interpolationQuality = .high
            context.cgContext.setShouldAntialias(true)
            context.cgContext.clip(
                to: CGRect(origin: .zero, size: outputSize)
            )

            // UIImage.draw applies the original image's rotation and mirroring.
            image.draw(in: drawRect)
        }

        guard let source = rendered.cgImage,
              let colorSpace = CGColorSpace(name: CGColorSpace.sRGB) else {
            return UIImage()
        }

        if source.colorSpace?.name == CGColorSpace.sRGB {
            return UIImage(
                cgImage: source,
                scale: 1,
                orientation: .up
            )
        }

        let bitmapInfo = CGBitmapInfo.byteOrder32Big.rawValue
            | CGImageAlphaInfo.premultipliedLast.rawValue

        guard let context = CGContext(
            data: nil,
            width: source.width,
            height: source.height,
            bitsPerComponent: 8,
            bytesPerRow: 0,
            space: colorSpace,
            bitmapInfo: bitmapInfo
        ) else {
            return UIImage()
        }

        context.interpolationQuality = .high
        context.setBlendMode(.copy)
        context.draw(
            source,
            in: CGRect(origin: .zero, size: outputSize)
        )

        guard let converted = context.makeImage() else {
            return UIImage()
        }

        return UIImage(
            cgImage: converted,
            scale: 1,
            orientation: .up
        )
    }

    static func pngData(
        _ image: UIImage,
        target: CGSize
    ) -> Data? {
        guard let outputSize = validatedSize(target) else {
            return nil
        }

        return autoreleasepool {
            let result = normalized(image, target: outputSize)

            guard let cgImage = result.cgImage,
                  cgImage.width == Int(outputSize.width),
                  cgImage.height == Int(outputSize.height) else {
                return nil
            }

            return result.pngData()
        }
    }

    private static func validatedSize(_ size: CGSize) -> CGSize? {
        guard size.width.isFinite,
              size.height.isFinite,
              size.width > 0,
              size.height > 0 else {
            return nil
        }

        let width = size.width.rounded()
        let height = size.height.rounded()

        guard width >= 1,
              height >= 1,
              width <= 16_384,
              height <= 16_384,
              width * height <= 67_108_864 else {
            return nil
        }

        return CGSize(width: width, height: height)
    }
}
