import UIKit

/// Simple brand-green week share image (CoreGraphics).
enum WeeklyShareCard {
    static func render(
        brand: String,
        title: String,
        lines: [String],
        size: CGSize = CGSize(width: 720, height: 420)
    ) -> UIImage? {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 2
        let renderer = UIGraphicsImageRenderer(size: size, format: format)
        return renderer.image { ctx in
            let cg = ctx.cgContext
            let colors = [
                UIColor(red: 0.933, green: 0.965, blue: 0.945, alpha: 1).cgColor,
                UIColor(red: 0.875, green: 0.941, blue: 0.902, alpha: 1).cgColor,
            ]
            if let gradient = CGGradient(
                colorsSpace: CGColorSpaceCreateDeviceRGB(),
                colors: colors as CFArray,
                locations: [0, 1]
            ) {
                cg.drawLinearGradient(
                    gradient,
                    start: .zero,
                    end: CGPoint(x: size.width, y: size.height),
                    options: []
                )
            } else {
                UIColor(red: 0.93, green: 0.96, blue: 0.94, alpha: 1).setFill()
                cg.fill(CGRect(origin: .zero, size: size))
            }

            let titleAttrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: 36, weight: .semibold),
                .foregroundColor: UIColor(red: 0.12, green: 0.16, blue: 0.14, alpha: 1),
            ]
            let lineAttrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: 22, weight: .medium),
                .foregroundColor: UIColor(red: 0.37, green: 0.44, blue: 0.40, alpha: 1),
            ]
            let brandAttrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: 20, weight: .semibold),
                .foregroundColor: UIColor(red: 0.18, green: 0.60, blue: 0.41, alpha: 1),
            ]

            (title as NSString).draw(at: CGPoint(x: 48, y: 52), withAttributes: titleAttrs)
            var y: CGFloat = 120
            for line in lines.prefix(6) {
                (line as NSString).draw(at: CGPoint(x: 48, y: y), withAttributes: lineAttrs)
                y += 36
            }
            (brand as NSString).draw(at: CGPoint(x: 48, y: size.height - 56), withAttributes: brandAttrs)
        }
    }

    static func writeTempPNG(
        brand: String,
        title: String,
        lines: [String]
    ) -> URL? {
        guard let image = render(brand: brand, title: title, lines: lines),
              let data = image.pngData() else { return nil }
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("5min-weekly-share.png")
        try? data.write(to: url, options: .atomic)
        return url
    }
}
