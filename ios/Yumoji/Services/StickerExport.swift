import CoreGraphics
import CoreTransferable
import Foundation
import ImageIO
import Photos
import UniformTypeIdentifiers

/// PNG bytes for a sticker. Transparency in `image` is kept when present.
enum StickerPNG {
    static func data(from image: CGImage) -> Data? {
        let output = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(
            output,
            UTType.png.identifier as CFString,
            1,
            nil
        ) else { return nil }
        CGImageDestinationAddImage(destination, image, nil)
        guard CGImageDestinationFinalize(destination) else { return nil }
        return output as Data
    }
}

/// Renders a sticker for export: tight transparent PNG when `.transparent`,
/// or a styled share card (background, drop shadow, vector decoration, watermark).
/// Backdrops live in `Services/StickerCardDecorations.swift`; overlays & watermark in `Services/StickerCardOverlays.swift`.
enum StickerExportRenderer {
    static let minSquareSide = 512
    static let maxSquareSide = 1280
    static let minPortraitWidth = 540
    static let maxPortraitWidth = 1080
    static let marginFraction = 0.095

    static func render(_ sticker: CGImage, background: ExportBackgroundOption) -> CGImage? {
        render(
            sticker,
            style: ExportCardStyle(
                background: background,
                decoration: .none,
                aspectRatio: .square,
                showsWatermark: false
            )
        )
    }

    static func render(
        _ sticker: CGImage,
        style: ExportCardStyle,
        maxDimensionOverride: Int? = nil
    ) -> CGImage? {
        if style.isTransparent {
            return sticker
        }
        return renderShareCard(sticker, style: style, maxDimensionOverride: maxDimensionOverride)
    }

    private static func canvasPixelSize(
        for sticker: CGImage,
        aspectRatio: ExportAspectRatio,
        maxDimensionOverride: Int?
    ) -> (width: Int, height: Int) {
        switch aspectRatio {
        case .square:
            let longSide = max(sticker.width, sticker.height)
            let desired = Int((Double(longSide) / (1.0 - 2.0 * marginFraction)).rounded())
            let cap = maxDimensionOverride ?? maxSquareSide
            let floor = min(minSquareSide, cap)
            let side = min(cap, max(floor, desired))
            return (side, side)

        case .portrait3x4:
            let desiredFromW = Double(sticker.width) / (1.0 - 2.0 * marginFraction)
            let desiredFromH = (Double(sticker.height) / (1.0 - 2.0 * marginFraction)) * 0.75
            let rawWidth = Int(max(desiredFromW, desiredFromH).rounded())
            let maxW: Int = {
                if let override = maxDimensionOverride {
                    return max(240, (override * 3) / 4)
                }
                return maxPortraitWidth
            }()
            let minW = min(minPortraitWidth, maxW)
            let clamped = min(maxW, max(minW, rawWidth))
            // Snap width to a multiple of 6 so height = width * 4 / 3 is always an even integer.
            let snappedWidth = max(6, ((clamped + 3) / 6) * 6)
            let height = (snappedWidth * 4) / 3
            return (snappedWidth, height)
        }
    }

    private static func renderShareCard(
        _ sticker: CGImage,
        style: ExportCardStyle,
        maxDimensionOverride: Int?
    ) -> CGImage? {
        guard sticker.width > 0, sticker.height > 0 else { return nil }
        let dims = canvasPixelSize(
            for: sticker,
            aspectRatio: style.aspectRatio,
            maxDimensionOverride: maxDimensionOverride
        )
        let canvasSize = CGSize(width: dims.width, height: dims.height)

        let colorSpace = CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()
        guard let context = CGContext(
            data: nil,
            width: dims.width,
            height: dims.height,
            bitsPerComponent: 8,
            bytesPerRow: 0,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return nil }

        let layout = StickerCardDecorations.layout(canvasSize: canvasSize, style: style)
        StickerCardDecorations.drawBaseBackdrop(
            style: style,
            canvasSize: canvasSize,
            layout: layout,
            in: context
        )

        let safe = layout.stickerSafeRect
        let scale = min(
            safe.width / CGFloat(sticker.width),
            safe.height / CGFloat(sticker.height)
        )
        let drawWidth = CGFloat(sticker.width) * scale
        let drawHeight = CGFloat(sticker.height) * scale
        let stickerRect = CGRect(
            x: safe.midX - drawWidth * 0.5,
            y: safe.midY - drawHeight * 0.5,
            width: drawWidth,
            height: drawHeight
        )

        // Cast a gentle physical sticker drop shadow onto the card surface.
        let minSide = min(canvasSize.width, canvasSize.height)
        let shadowAlpha: CGFloat = style.background.prefersLightForeground ? 0.42 : 0.19
        let shadowHex: UInt = style.background.prefersLightForeground ? 0x000000 : 0x4A3219
        context.saveGState()
        context.setShadow(
            offset: CGSize(width: 0, height: -max(3.0, minSide * 0.0085)),
            blur: max(8.0, minSide * 0.022),
            color: RGBAColor(hex: shadowHex).cgColor(alpha: shadowAlpha)
        )
        context.interpolationQuality = .high
        context.draw(sticker, in: stickerRect)
        context.restoreGState()

        StickerCardOverlays.drawForegroundDecoration(
            style: style,
            canvasSize: canvasSize,
            stickerRect: stickerRect,
            in: context
        )

        StickerCardOverlays.drawWatermark(
            style: style,
            canvasSize: canvasSize,
            layout: layout,
            in: context
        )

        return context.makeImage()
    }
}

/// A sticker PNG handed to the system share sheet, named `Yumoji.png`.
struct StickerPNGFile: Transferable {
    let sticker: CGImage
    let style: ExportCardStyle

    init(image: CGImage) {
        self.sticker = image
        self.style = ExportCardStyle(background: .transparent, showsWatermark: false)
    }

    init(sticker: CGImage, style: ExportCardStyle) {
        self.sticker = sticker
        self.style = style
    }

    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(exportedContentType: .png) { item in
            guard let rendered = StickerExportRenderer.render(item.sticker, style: item.style),
                  let data = StickerPNG.data(from: rendered)
            else {
                throw StickerSaveError.failed
            }
            let directory = FileManager.default.temporaryDirectory
                .appendingPathComponent(UUID().uuidString, isDirectory: true)
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            let url = directory.appendingPathComponent("Yumoji.png")
            try data.write(to: url, options: .atomic)
            return SentTransferredFile(url)
        }
    }
}

enum StickerSaveError: Error, Equatable {
    case denied
    case failed
}

/// Add-only photo library access. `.limited` is a read-write state and cannot add stickers here.
enum PhotoLibraryAddAccess {
    static func isAllowed(_ status: PHAuthorizationStatus) -> Bool {
        status == .authorized
    }
}

protocol StickerLibrarySaving: Sendable {
    func savePNG(_ data: Data) async throws
}

struct PhotoLibraryStickerSaver: StickerLibrarySaving {
    func savePNG(_ data: Data) async throws {
        var status = PHPhotoLibrary.authorizationStatus(for: .addOnly)
        if status == .notDetermined {
            status = await PHPhotoLibrary.requestAuthorization(for: .addOnly)
        }
        guard PhotoLibraryAddAccess.isAllowed(status) else {
            throw StickerSaveError.denied
        }
        do {
            try await PHPhotoLibrary.shared().performChanges {
                let creation = PHAssetCreationRequest.forAsset()
                creation.addResource(with: .photo, data: data, options: nil)
            }
        } catch {
            throw StickerSaveError.failed
        }
    }
}
