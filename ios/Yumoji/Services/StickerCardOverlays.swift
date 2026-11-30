import CoreGraphics
import CoreText
import Foundation
import UIKit

/// Foreground decorative overlays (washi tape, sparkles) and CoreText adaptive brand watermark.
/// Note: `context` uses standard CoreGraphics coordinates where `(0, 0)` is bottom-left and `y` grows upward.
enum StickerCardOverlays {

    static func drawForegroundDecoration(
        style: ExportCardStyle,
        canvasSize: CGSize,
        stickerRect: CGRect,
        in context: CGContext
    ) {
        switch style.decoration {
        case .none, .polaroid, .postageStamp:
            break
        case .washiTape:
            drawWashiTape(canvasSize: canvasSize, style: style, in: context)
        case .sparkles:
            drawSparkles(canvasSize: canvasSize, stickerRect: stickerRect, style: style, in: context)
        }
    }

    private static func drawWashiTape(canvasSize: CGSize, style: ExportCardStyle, in context: CGContext) {
        let minSide = min(canvasSize.width, canvasSize.height)
        let tapeWidth = minSide * 0.34
        let tapeHeight = minSide * 0.072
        let center = CGPoint(x: canvasSize.width * 0.5, y: canvasSize.height - minSide * 0.088)
        let angle: CGFloat = -0.055

        context.saveGState()
        context.translateBy(x: center.x, y: center.y)
        context.rotate(by: angle)

        let halfW = tapeWidth * 0.5
        let halfH = tapeHeight * 0.5
        let serrationCount = 7
        let toothDepth = tapeHeight * 0.11

        let tapePath = CGMutablePath()
        tapePath.move(to: CGPoint(x: -halfW, y: -halfH))
        for i in 1...serrationCount {
            let t = CGFloat(i) / CGFloat(serrationCount)
            let y = -halfH + tapeHeight * t
            let x = -halfW + (i.isMultiple(of: 2) ? 0 : toothDepth)
            tapePath.addLine(to: CGPoint(x: x, y: y))
        }
        tapePath.addLine(to: CGPoint(x: halfW, y: halfH))
        for i in 1...serrationCount {
            let t = CGFloat(serrationCount - i) / CGFloat(serrationCount)
            let y = -halfH + tapeHeight * t
            let x = halfW - (i.isMultiple(of: 2) ? 0 : toothDepth)
            tapePath.addLine(to: CGPoint(x: x, y: y))
        }
        tapePath.closeSubpath()

        let baseColor = style.background.prefersLightForeground
            ? RGBAColor(hex: 0xF5B994)
            : RGBAColor(hex: 0xF38B67)

        context.saveGState()
        context.setShadow(
            offset: CGSize(width: 0, height: -max(2.0, minSide * 0.004)),
            blur: max(4.0, minSide * 0.009),
            color: RGBAColor(hex: 0x3A2414).cgColor(alpha: 0.16)
        )
        context.addPath(tapePath)
        context.setFillColor(baseColor.cgColor(alpha: 0.82))
        context.fillPath()
        context.restoreGState()

        context.addPath(tapePath)
        context.clip()
        let stripeSpacing = tapeHeight * 0.36
        context.setStrokeColor(RGBAColor(hex: 0xFFFDF9).cgColor(alpha: 0.38))
        context.setLineWidth(max(1.5, tapeHeight * 0.08))
        var x = -halfW - tapeHeight
        while x <= halfW + tapeHeight {
            context.move(to: CGPoint(x: x, y: -halfH - 2))
            context.addLine(to: CGPoint(x: x + tapeHeight, y: halfH + 2))
            x += stripeSpacing
        }
        context.strokePath()

        context.restoreGState()
    }

    private static func drawSparkles(
        canvasSize: CGSize,
        stickerRect: CGRect,
        style: ExportCardStyle,
        in context: CGContext
    ) {
        let w = canvasSize.width
        let h = canvasSize.height
        let minSide = min(w, h)
        let primary = style.background.prefersLightForeground
            ? RGBAColor(hex: 0xFFE39E)
            : RGBAColor(hex: 0xEE8448)
        let secondary = style.background.prefersLightForeground
            ? RGBAColor(hex: 0xF7BFA0)
            : RGBAColor(hex: 0xE5AA46)
        _ = stickerRect

        let anchors: [(CGPoint, CGFloat, RGBAColor, CGFloat)] = [
            (CGPoint(x: w * 0.13, y: h * 0.86), minSide * 0.036, primary, 0.90),
            (CGPoint(x: w * 0.19, y: h * 0.80), minSide * 0.017, secondary, 0.78),
            (CGPoint(x: w * 0.86, y: h * 0.83), minSide * 0.030, secondary, 0.88),
            (CGPoint(x: w * 0.14, y: h * 0.17), minSide * 0.026, secondary, 0.82),
            (CGPoint(x: w * 0.85, y: h * 0.22), minSide * 0.033, primary, 0.88),
            (CGPoint(x: w * 0.79, y: h * 0.28), minSide * 0.015, secondary, 0.75),
        ]

        context.saveGState()
        for (center, radius, color, alpha) in anchors {
            let path = fourPointStarPath(center: center, radius: radius)
            context.addPath(path)
            context.setFillColor(color.cgColor(alpha: alpha))
            context.fillPath()
        }

        let dots: [(CGPoint, CGFloat)] = [
            (CGPoint(x: w * 0.22, y: h * 0.88), minSide * 0.0055),
            (CGPoint(x: w * 0.81, y: h * 0.87), minSide * 0.0050),
            (CGPoint(x: w * 0.19, y: h * 0.13), minSide * 0.0050),
        ]
        context.setFillColor(primary.cgColor(alpha: 0.65))
        for (pt, r) in dots {
            context.fillEllipse(in: CGRect(x: pt.x - r, y: pt.y - r, width: r * 2, height: r * 2))
        }
        context.restoreGState()
    }

    static func fourPointStarPath(center: CGPoint, radius: CGFloat) -> CGPath {
        let path = CGMutablePath()
        let waist = radius * 0.20
        let top = CGPoint(x: center.x, y: center.y + radius)
        let right = CGPoint(x: center.x + radius, y: center.y)
        let bottom = CGPoint(x: center.x, y: center.y - radius)
        let left = CGPoint(x: center.x - radius, y: center.y)

        path.move(to: top)
        path.addQuadCurve(to: right, control: CGPoint(x: center.x + waist, y: center.y + waist))
        path.addQuadCurve(to: bottom, control: CGPoint(x: center.x + waist, y: center.y - waist))
        path.addQuadCurve(to: left, control: CGPoint(x: center.x - waist, y: center.y - waist))
        path.addQuadCurve(to: top, control: CGPoint(x: center.x - waist, y: center.y + waist))
        path.closeSubpath()
        return path
    }

    // MARK: - Watermark

    static func drawWatermark(
        style: ExportCardStyle,
        canvasSize: CGSize,
        layout: StickerCardDecorations.CardLayout,
        in context: CGContext
    ) {
        guard style.showsWatermark, !style.isTransparent else { return }

        let minSide = min(canvasSize.width, canvasSize.height)
        let fontSize = max(14.0, (minSide * 0.028).rounded())

        let useLightInk: Bool = {
            if layout.watermarkOnLightPaper { return false }
            switch style.background {
            case .transparent:
                return false
            case .paper(let p):
                return p.baseColor.relativeLuminance < 0.45
            case .solid(let c):
                return c.relativeLuminance < 0.45
            case .gradient(let g):
                return g.bottomColor.relativeLuminance < 0.45
            }
        }()

        let ink = useLightInk ? RGBAColor(hex: 0xFFF9F2) : RGBAColor(hex: 0x4A3626)
        let inkAlpha: CGFloat = layout.watermarkOnLightPaper ? 0.66 : (useLightInk ? 0.74 : 0.56)
        let uiColor = UIColor(
            red: CGFloat(ink.red),
            green: CGFloat(ink.green),
            blue: CGFloat(ink.blue),
            alpha: inkAlpha
        )

        let baseFont = UIFont.systemFont(ofSize: fontSize, weight: .semibold)
        let roundedFont: UIFont = {
            if let desc = baseFont.fontDescriptor.withDesign(.rounded) {
                return UIFont(descriptor: desc, size: fontSize)
            }
            return baseFont
        }()

        let attributes: [NSAttributedString.Key: Any] = [
            .font: roundedFont,
            .foregroundColor: uiColor,
            .kern: fontSize * 0.02,
        ]
        let attrString = NSAttributedString(string: "Yumoji", attributes: attributes)
        let line = CTLineCreateWithAttributedString(attrString)
        var ascent: CGFloat = 0
        var descent: CGFloat = 0
        var leading: CGFloat = 0
        let textWidth = CGFloat(CTLineGetTypographicBounds(line, &ascent, &descent, &leading))

        let starRadius = fontSize * 0.36
        let spacing = fontSize * 0.30
        let rightEdge = layout.watermarkRightCenter.x
        let centerY = layout.watermarkRightCenter.y

        let textX = rightEdge - textWidth
        let baselineY = centerY - (ascent - descent) * 0.5
        let starCenter = CGPoint(x: textX - spacing - starRadius, y: centerY)

        context.saveGState()
        let star = fourPointStarPath(center: starCenter, radius: starRadius)
        context.addPath(star)
        context.setFillColor(ink.cgColor(alpha: inkAlpha))
        context.fillPath()

        context.textMatrix = .identity
        context.textPosition = CGPoint(x: textX, y: baselineY)
        CTLineDraw(line, context)
        context.restoreGState()
    }
}
