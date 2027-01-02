import SwiftUI

/// 七段电子表：现代细段 + 系统灰底盘，几何与各端对齐（viewBox 144×48）。
struct DigitalWatchTime: View {
    let text: String
    let color: Color
    /// 运行中冒号闪烁（约 1s 周期）
    var blinking: Bool = false

    private static let watchW: CGFloat = 144
    private static let watchH: CGFloat = 48
    /// 熄灭段底盘：系统灰，不随亮段染色（随外观自适应）
    private static let chassis = FiveMinColor.ring.opacity(0.55)

    /// Fixed digit slot x positions (oy = 5) — precomputed once.
    private static let digitSlotXs: [CGFloat] = [2, 34, 78, 110]
    private static let digitSlotOY: CGFloat = 5
    private static let colonOX: CGFloat = 64

    /// Cached segment paths per digit slot (template translated to slot origin).
    private static let slotSegMaps: [[Character: CGPath]] = digitSlotXs.map {
        DigitGeometry.segMap(ox: $0, oy: digitSlotOY)
    }

    var body: some View {
        TimelineView(.animation(minimumInterval: blinking ? 0.5 : 60, paused: !blinking)) { context in
            let colonLit = !blinking || Int(context.date.timeIntervalSinceReferenceDate * 2) % 2 == 0
            Canvas { canvas, size in
                let scale = min(size.width / Self.watchW, size.height / Self.watchH)
                let dx = (size.width - Self.watchW * scale) / 2
                let dy = (size.height - Self.watchH * scale) / 2
                canvas.concatenate(
                    CGAffineTransform.identity
                        .translatedBy(x: dx, y: dy)
                        .scaledBy(x: scale, y: scale)
                )
                drawWatch(
                    context: canvas,
                    text: text,
                    color: color,
                    colonOpacity: colonLit ? 1 : 0.22
                )
            }
        }
        .aspectRatio(Self.watchW / Self.watchH, contentMode: .fit)
        .accessibilityHidden(true)
    }

    private func drawWatch(
        context: GraphicsContext,
        text: String,
        color: Color,
        colonOpacity: Double
    ) {
        // Four-digit face: MM:SS normally; HH:MM once overtime passes 59:59.
        let parts = text.split(separator: ":")
        let face = parts.count >= 3 ? "\(parts[0]):\(parts[1])" : text
        let digits = face.filter(\.isNumber).map { Int(String($0)) ?? 0 }
        let padded = Array(repeating: 0, count: max(0, 4 - digits.count)) + digits.suffix(4)
        // Slots: d0 d1 · colon · d2 d3 — segment paths cached per digit slot.
        for (di, segs) in Self.slotSegMaps.enumerated() {
            DigitGeometry.drawDigit(
                context: context,
                d: padded[di],
                segs: segs,
                color: color,
                chassis: Self.chassis
            )
            if di == 1 {
                DigitGeometry.drawColon(
                    context: context,
                    ox: Self.colonOX,
                    oy: Self.digitSlotOY,
                    color: color.opacity(colonOpacity)
                )
            }
        }
    }
}

/// Static seven-segment geometry — paths built once, reused every Canvas paint.
private enum DigitGeometry {
    private static let digitSegs = [
        "abcdef", "bc", "abged", "abgcd", "fgbc",
        "afgcd", "afgcde", "abc", "abcdefg", "abfgcd",
    ]

    static func segMap(ox: CGFloat, oy: CGFloat) -> [Character: CGPath] {
        let dw: CGFloat = 24
        let dh: CGFloat = 38
        let t: CGFloat = 3
        let gap: CGFloat = 1.25
        let mid = dh / 2
        let inset: CGFloat = 2.2
        return [
            "a": hBar(ox + inset, oy, dw - inset * 2, t),
            "g": hBar(ox + inset, oy + mid - t / 2, dw - inset * 2, t),
            "d": hBar(ox + inset, oy + dh - t, dw - inset * 2, t),
            "f": vBar(ox, oy + t + gap, mid - t - gap * 2, t),
            "b": vBar(ox + dw - t, oy + t + gap, mid - t - gap * 2, t),
            "e": vBar(ox, oy + mid + gap, mid - t - gap * 2, t),
            "c": vBar(ox + dw - t, oy + mid + gap, mid - t - gap * 2, t),
        ]
    }

    static func drawDigit(
        context: GraphicsContext,
        d: Int,
        segs: [Character: CGPath],
        color: Color,
        chassis: Color
    ) {
        let on = digitSegs[min(max(d, 0), 9)]
        for (key, path) in segs {
            let fill = on.contains(key) ? color : chassis
            context.fill(Path(path), with: .color(fill))
        }
    }

    static func drawColon(context: GraphicsContext, ox: CGFloat, oy: CGFloat, color: Color) {
        let cx = ox + 6
        let r: CGFloat = 2.15
        context.fill(
            Path(ellipseIn: CGRect(x: cx - r, y: oy + 11 - r, width: r * 2, height: r * 2)),
            with: .color(color)
        )
        context.fill(
            Path(ellipseIn: CGRect(x: cx - r, y: oy + 27 - r, width: r * 2, height: r * 2)),
            with: .color(color)
        )
    }

    private static func hBar(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ t: CGFloat) -> CGPath {
        let tip = t * 0.55
        let p = CGMutablePath()
        p.move(to: CGPoint(x: x, y: y + t / 2))
        p.addLine(to: CGPoint(x: x + tip, y: y))
        p.addLine(to: CGPoint(x: x + w - tip, y: y))
        p.addLine(to: CGPoint(x: x + w, y: y + t / 2))
        p.addLine(to: CGPoint(x: x + w - tip, y: y + t))
        p.addLine(to: CGPoint(x: x + tip, y: y + t))
        p.closeSubpath()
        return p
    }

    private static func vBar(_ x: CGFloat, _ y: CGFloat, _ h: CGFloat, _ t: CGFloat) -> CGPath {
        let tip = t * 0.55
        let p = CGMutablePath()
        p.move(to: CGPoint(x: x + t / 2, y: y))
        p.addLine(to: CGPoint(x: x + t, y: y + tip))
        p.addLine(to: CGPoint(x: x + t, y: y + h - tip))
        p.addLine(to: CGPoint(x: x + t / 2, y: y + h))
        p.addLine(to: CGPoint(x: x, y: y + h - tip))
        p.addLine(to: CGPoint(x: x, y: y + tip))
        p.closeSubpath()
        return p
    }
}
