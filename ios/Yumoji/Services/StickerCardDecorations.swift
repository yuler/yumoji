import CoreGraphics
import Foundation

/// Pure CoreGraphics layout metrics and base backdrops (solid, gradient, paper, Polaroid, stamp).
/// Foreground overlays (washi tape, sparkles) and watermark live in `Services/StickerCardOverlays.swift`.
/// Note: `context` uses standard CoreGraphics coordinates where `(0, 0)` is bottom-left and `y` grows upward.
enum StickerCardDecorations {

    // MARK: - Layout Metrics

    struct CardLayout {
        /// Region filled with the user's selected background.
        let backgroundRect: CGRect
        /// Safe region inside which the sticker is centered and scaled.
        let stickerSafeRect: CGRect
        /// Anchor point `(maxX, centerY)` for the right-aligned watermark.
        let watermarkRightCenter: CGPoint
        /// Whether the watermark sits on light Polaroid paper regardless of card background.
        let watermarkOnLightPaper: Bool
    }

    static func layout(canvasSize: CGSize, style: ExportCardStyle) -> CardLayout {
        let w = canvasSize.width
        let h = canvasSize.height
        let minSide = min(w, h)
        let fullRect = CGRect(origin: .zero, size: canvasSize)

        switch style.decoration {
        case .none:
            let inset = minSide * 0.095
            let bottomExtra = style.showsWatermark ? minSide * 0.035 : 0
            let safe = CGRect(
                x: inset,
                y: inset + bottomExtra,
                width: w - 2 * inset,
                height: h - 2 * inset - bottomExtra
            )
            return CardLayout(
                backgroundRect: fullRect,
                stickerSafeRect: safe,
                watermarkRightCenter: CGPoint(x: w - minSide * 0.052, y: minSide * 0.052),
                watermarkOnLightPaper: false
            )

        case .polaroid:
            let sideMargin = minSide * 0.068
            let topMargin = minSide * 0.068
            let bottomChin = h * 0.185
            let windowRect = CGRect(
                x: sideMargin,
                y: bottomChin,
                width: w - 2 * sideMargin,
                height: h - topMargin - bottomChin
            )
            let innerPad = min(windowRect.width, windowRect.height) * 0.085
            let safe = windowRect.insetBy(dx: innerPad, dy: innerPad)
            return CardLayout(
                backgroundRect: windowRect,
                stickerSafeRect: safe,
                watermarkRightCenter: CGPoint(x: w - sideMargin, y: bottomChin * 0.48),
                watermarkOnLightPaper: true
            )

        case .washiTape:
            let inset = minSide * 0.10
            let topTapeReserve = minSide * 0.065
            let bottomExtra = style.showsWatermark ? minSide * 0.035 : 0
            let safe = CGRect(
                x: inset,
                y: inset + bottomExtra,
                width: w - 2 * inset,
                height: h - 2 * inset - topTapeReserve - bottomExtra
            )
            return CardLayout(
                backgroundRect: fullRect,
                stickerSafeRect: safe,
                watermarkRightCenter: CGPoint(x: w - minSide * 0.052, y: minSide * 0.052),
                watermarkOnLightPaper: false
            )

        case .sparkles:
            let inset = minSide * 0.115
            let bottomExtra = style.showsWatermark ? minSide * 0.03 : 0
            let safe = CGRect(
                x: inset,
                y: inset + bottomExtra,
                width: w - 2 * inset,
                height: h - 2 * inset - bottomExtra
            )
            return CardLayout(
                backgroundRect: fullRect,
                stickerSafeRect: safe,
                watermarkRightCenter: CGPoint(x: w - minSide * 0.052, y: minSide * 0.052),
                watermarkOnLightPaper: false
            )

        case .postageStamp:
            let outerInset = minSide * 0.065
            let frameWidth = minSide * 0.052
            let windowRect = fullRect.insetBy(dx: outerInset + frameWidth, dy: outerInset + frameWidth)
            let innerPad = min(windowRect.width, windowRect.height) * 0.085
            let bottomExtra = style.showsWatermark ? minSide * 0.03 : 0
            let safe = CGRect(
                x: windowRect.minX + innerPad,
                y: windowRect.minY + innerPad + bottomExtra,
                width: windowRect.width - 2 * innerPad,
                height: windowRect.height - 2 * innerPad - bottomExtra
            )
            return CardLayout(
                backgroundRect: fullRect,
                stickerSafeRect: safe,
                watermarkRightCenter: CGPoint(
                    x: windowRect.maxX - minSide * 0.028,
                    y: windowRect.minY + minSide * 0.034
                ),
                watermarkOnLightPaper: false
            )
        }
    }

    // MARK: - Backgrounds

    static func drawBaseBackdrop(
        style: ExportCardStyle,
        canvasSize: CGSize,
        layout: CardLayout,
        in context: CGContext
    ) {
        let fullRect = CGRect(origin: .zero, size: canvasSize)
        if style.decoration == .polaroid {
            // Warm Polaroid instant film paper fills the entire card.
            let paper = RGBAColor(hex: 0xFFFDF8)
            context.setFillColor(paper.cgColor)
            context.fill(fullRect)

            context.saveGState()
            let radius = min(canvasSize.width, canvasSize.height) * 0.018
            let windowPath = CGPath(
                roundedRect: layout.backgroundRect,
                cornerWidth: radius,
                cornerHeight: radius,
                transform: nil
            )
            context.addPath(windowPath)
            context.clip()
            drawBackgroundOption(style.background, in: layout.backgroundRect, context: context)
            context.restoreGState()

            // Subtle inner window border so light paper backgrounds still read clearly.
            let borderPath = CGPath(
                roundedRect: layout.backgroundRect,
                cornerWidth: radius,
                cornerHeight: radius,
                transform: nil
            )
            context.saveGState()
            context.addPath(borderPath)
            context.setStrokeColor(RGBAColor(hex: 0x4A3626).cgColor(alpha: 0.09))
            context.setLineWidth(max(1.5, min(canvasSize.width, canvasSize.height) * 0.0022))
            context.strokePath()
            context.restoreGState()
        } else {
            drawBackgroundOption(style.background, in: fullRect, context: context)
            if style.decoration == .postageStamp {
                drawPostageStampFrame(canvasSize: canvasSize, style: style, in: context)
            }
        }
    }

    static func drawBackgroundOption(
        _ option: ExportBackgroundOption,
        in rect: CGRect,
        context: CGContext
    ) {
        switch option {
        case .transparent:
            break
        case .solid(let color):
            context.setFillColor(color.cgColor)
            context.fill(rect)
        case .gradient(let preset):
            drawLinearGradient(top: preset.topColor, bottom: preset.bottomColor, in: rect, context: context)
        case .paper(let paper):
            drawPaper(paper, in: rect, context: context)
        }
    }

    private static func drawLinearGradient(
        top: RGBAColor,
        bottom: RGBAColor,
        in rect: CGRect,
        context: CGContext
    ) {
        let space = CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()
        let colors = [top.cgColor, bottom.cgColor] as CFArray
        let locations: [CGFloat] = [0.0, 1.0]
        guard let gradient = CGGradient(colorsSpace: space, colors: colors, locations: locations) else {
            context.setFillColor(top.cgColor)
            context.fill(rect)
            return
        }
        context.saveGState()
        context.clip(to: rect)
        // Standard CGContext: maxY is visual top, minY is visual bottom.
        context.drawLinearGradient(
            gradient,
            start: CGPoint(x: rect.midX, y: rect.maxY),
            end: CGPoint(x: rect.midX, y: rect.minY),
            options: [.drawsBeforeStartLocation, .drawsAfterEndLocation]
        )
        context.restoreGState()
    }

    private static func drawPaper(_ paper: ExportPaperStyle, in rect: CGRect, context: CGContext) {
        context.setFillColor(paper.baseColor.cgColor)
        context.fill(rect)

        let minSide = min(rect.width, rect.height)
        context.saveGState()
        context.clip(to: rect)

        switch paper {
        case .warmDotGrid:
            let step = max(16.0, (minSide / 22.0).rounded())
            let radius = max(1.3, step * 0.08)
            let cols = Int(rect.width / step)
            let rows = Int(rect.height / step)
            let startX = rect.minX + (rect.width - CGFloat(cols) * step) * 0.5
            let startY = rect.minY + (rect.height - CGFloat(rows) * step) * 0.5
            context.setFillColor(paper.patternColor.cgColor(alpha: 0.55))
            for r in 0...rows {
                let y = startY + CGFloat(r) * step
                for c in 0...cols {
                    let x = startX + CGFloat(c) * step
                    let dotRect = CGRect(x: x - radius, y: y - radius, width: radius * 2, height: radius * 2)
                    context.fillEllipse(in: dotRect)
                }
            }

        case .creamGraph:
            let step = max(18.0, (minSide / 20.0).rounded())
            let lineWidth = max(1.0, minSide * 0.0018)
            let cols = Int(rect.width / step)
            let rows = Int(rect.height / step)
            let startX = rect.minX + (rect.width - CGFloat(cols) * step) * 0.5
            let startY = rect.minY + (rect.height - CGFloat(rows) * step) * 0.5
            context.setStrokeColor(paper.patternColor.cgColor(alpha: 0.65))
            context.setLineWidth(lineWidth)
            for c in 0...cols {
                let x = startX + CGFloat(c) * step
                context.move(to: CGPoint(x: x, y: rect.minY))
                context.addLine(to: CGPoint(x: x, y: rect.maxY))
            }
            for r in 0...rows {
                let y = startY + CGFloat(r) * step
                context.move(to: CGPoint(x: rect.minX, y: y))
                context.addLine(to: CGPoint(x: rect.maxX, y: y))
            }
            context.strokePath()
        }

        context.restoreGState()
    }

    // MARK: - Foreground Decorations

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

    private static func drawPostageStampFrame(
        canvasSize: CGSize,
        style: ExportCardStyle,
        in context: CGContext
    ) {
        let minSide = min(canvasSize.width, canvasSize.height)
        let outerInset = minSide * 0.065
        let frameWidth = minSide * 0.052
        let fullRect = CGRect(origin: .zero, size: canvasSize)
        let outerRect = fullRect.insetBy(dx: outerInset, dy: outerInset)
        let innerRect = outerRect.insetBy(dx: frameWidth, dy: frameWidth)

        // Subtle outer mat veil so the white perforated edges pop on light backgrounds too.
        context.saveGState()
        let matVeil = CGMutablePath()
        matVeil.addRect(fullRect)
        matVeil.addRect(innerRect)
        context.addPath(matVeil)
        context.setFillColor(RGBAColor(hex: 0x4A3626).cgColor(alpha: 0.06))
        context.drawPath(using: .eoFill)
        context.restoreGState()

        let perfRadius = max(5.0, minSide * 0.015)
        let targetSpacing = perfRadius * 3.1

        let holesPath = CGMutablePath()
        let hCount = max(6, Int((outerRect.width / targetSpacing).rounded()))
        for i in 0...hCount {
            let x = outerRect.minX + outerRect.width * (CGFloat(i) / CGFloat(hCount))
            holesPath.addEllipse(in: CGRect(x: x - perfRadius, y: outerRect.minY - perfRadius, width: perfRadius * 2, height: perfRadius * 2))
            holesPath.addEllipse(in: CGRect(x: x - perfRadius, y: outerRect.maxY - perfRadius, width: perfRadius * 2, height: perfRadius * 2))
        }
        let vCount = max(6, Int((outerRect.height / targetSpacing).rounded()))
        for i in 0...vCount {
            let y = outerRect.minY + outerRect.height * (CGFloat(i) / CGFloat(vCount))
            holesPath.addEllipse(in: CGRect(x: outerRect.minX - perfRadius, y: y - perfRadius, width: perfRadius * 2, height: perfRadius * 2))
            holesPath.addEllipse(in: CGRect(x: outerRect.maxX - perfRadius, y: y - perfRadius, width: perfRadius * 2, height: perfRadius * 2))
        }

        // Even-odd clip that excludes `innerRect` and `holesPath` so only the scalloped stamp ring is filled.
        let allowedClip = CGMutablePath()
        allowedClip.addRect(fullRect)
        allowedClip.addRect(innerRect)
        allowedClip.addPath(holesPath)

        context.saveGState()
        context.addPath(allowedClip)
        context.clip(using: .evenOdd)

        context.setShadow(
            offset: CGSize(width: 0, height: max(2.0, minSide * 0.005)),
            blur: max(6.0, minSide * 0.014),
            color: RGBAColor(hex: 0x3A2818).cgColor(alpha: 0.16)
        )
        context.setFillColor(RGBAColor(hex: 0xFFFDF8).cgColor)
        context.fill(outerRect)
        context.restoreGState()

        // Inner philatelic hairline frame inside the stamp window.
        let hairlineRect = innerRect.insetBy(dx: minSide * 0.012, dy: minSide * 0.012)
        let hairlineInk = style.background.prefersLightForeground
            ? RGBAColor(hex: 0xFFF9F2).cgColor(alpha: 0.28)
            : RGBAColor(hex: 0x8B735B).cgColor(alpha: 0.28)
        context.saveGState()
        context.setStrokeColor(hairlineInk)
        context.setLineWidth(max(1.2, minSide * 0.002))
        context.stroke(hairlineRect)
        context.restoreGState()
    }
}
