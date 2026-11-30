import CoreGraphics
import ImageIO
import Photos
import XCTest
@testable import Yumoji

final class StickerExportTests: XCTestCase {
    func testPNGKeepsTransparentPixels() throws {
        let image = try XCTUnwrap(rgbaImage(pixels: [
            [0, 0, 0, 0, 255, 0, 0, 255],
        ]))
        let data = try XCTUnwrap(StickerPNG.data(from: image))
        let source = try XCTUnwrap(CGImageSourceCreateWithData(data as CFData, nil))
        let decoded = try XCTUnwrap(CGImageSourceCreateImageAtIndex(source, 0, nil))
        let pixels = try XCTUnwrap(PixelReader(decoded))

        XCTAssertEqual(pixels.width, 2)
        XCTAssertEqual(pixels.pixel(x: 0, y: 0).a, 0)
        XCTAssertEqual(pixels.pixel(x: 1, y: 0), RGBA(r: 255, g: 0, b: 0, a: 255))
    }

    func testOnlyAuthorizedAddAccessCanSave() {
        XCTAssertTrue(PhotoLibraryAddAccess.isAllowed(.authorized))
        XCTAssertFalse(PhotoLibraryAddAccess.isAllowed(.denied))
        XCTAssertFalse(PhotoLibraryAddAccess.isAllowed(.restricted))
        XCTAssertFalse(PhotoLibraryAddAccess.isAllowed(.notDetermined))
        XCTAssertFalse(PhotoLibraryAddAccess.isAllowed(.limited))
    }

    func testRendererTransparentReturnsOriginalImageRegardlessOfCardOptions() throws {
        let sticker = TestImages.solid(width: 200, height: 100, color: RGB(r: 240, g: 80, b: 40))
        let style = ExportCardStyle(
            background: .transparent,
            decoration: .polaroid,
            aspectRatio: .portrait3x4,
            showsWatermark: true
        )
        let rendered = try XCTUnwrap(StickerExportRenderer.render(sticker, style: style))
        XCTAssertEqual(rendered.width, 200)
        XCTAssertEqual(rendered.height, 100)
        XCTAssertEqual(style.signature, "transparent")
    }

    func testRendererSolidProducesSquareCardWithBackgroundAndCenteredSticker() throws {
        let sticker = TestImages.solid(width: 400, height: 200, color: RGB(r: 30, g: 140, b: 220))
        let bg = RGBAColor(hex: 0xFDEBD2)
        let rendered = try XCTUnwrap(StickerExportRenderer.render(sticker, background: .solid(bg)))

        XCTAssertEqual(rendered.width, rendered.height)
        XCTAssertGreaterThanOrEqual(rendered.width, StickerExportRenderer.minSquareSide)
        XCTAssertLessThanOrEqual(rendered.width, StickerExportRenderer.maxSquareSide)

        let pixels = try XCTUnwrap(PixelReader(rendered))
        let corner = pixels.pixel(x: 4, y: 4)
        XCTAssertEqual(corner.a, 255)
        XCTAssertLessThanOrEqual(abs(Int(corner.r) - 0xFD), 2)
        XCTAssertLessThanOrEqual(abs(Int(corner.g) - 0xEB), 2)
        XCTAssertLessThanOrEqual(abs(Int(corner.b) - 0xD2), 2)

        let center = pixels.pixel(x: rendered.width / 2, y: rendered.height / 2)
        XCTAssertLessThanOrEqual(abs(Int(center.r) - 30), 3)
        XCTAssertLessThanOrEqual(abs(Int(center.g) - 140), 3)
        XCTAssertLessThanOrEqual(abs(Int(center.b) - 220), 3)
    }

    func testRendererPortrait3x4ProducesExactAspectRatio() throws {
        let sticker = TestImages.solid(width: 360, height: 360, color: RGB(r: 220, g: 90, b: 60))
        let style = ExportCardStyle(
            background: .solid(RGBAColor(hex: 0xD6ECE2)),
            decoration: .none,
            aspectRatio: .portrait3x4,
            showsWatermark: false
        )
        let rendered = try XCTUnwrap(StickerExportRenderer.render(sticker, style: style))
        XCTAssertEqual(rendered.width * 4, rendered.height * 3)
        XCTAssertGreaterThanOrEqual(rendered.width, StickerExportRenderer.minPortraitWidth)
        XCTAssertLessThanOrEqual(rendered.width, StickerExportRenderer.maxPortraitWidth)
    }

    func testRendererGradientDrawsTopToBottomUpright() throws {
        let sticker = TestImages.solid(width: 120, height: 120, color: RGB(r: 255, g: 255, b: 255))
        let preset = ExportGradientPreset.peachGlow
        let style = ExportCardStyle(
            background: .gradient(preset),
            decoration: .none,
            aspectRatio: .square,
            showsWatermark: false
        )
        let rendered = try XCTUnwrap(StickerExportRenderer.render(sticker, style: style))
        let pixels = try XCTUnwrap(PixelReader(rendered))

        // PixelReader rows run top-to-bottom: y=4 is visual top, y=height-5 is visual bottom.
        let topSample = pixels.pixel(x: 12, y: 4)
        let bottomSample = pixels.pixel(x: 12, y: rendered.height - 5)

        let expectedTopR = Int((preset.topColor.red * 255).rounded())
        let expectedBottomR = Int((preset.bottomColor.red * 255).rounded())
        let expectedTopG = Int((preset.topColor.green * 255).rounded())
        let expectedBottomG = Int((preset.bottomColor.green * 255).rounded())

        XCTAssertLessThanOrEqual(abs(Int(topSample.r) - expectedTopR), 4)
        XCTAssertLessThanOrEqual(abs(Int(topSample.g) - expectedTopG), 4)
        XCTAssertLessThanOrEqual(abs(Int(bottomSample.r) - expectedBottomR), 4)
        XCTAssertLessThanOrEqual(abs(Int(bottomSample.g) - expectedBottomG), 4)
    }

    func testRendererPaperPatternsDrawTextureOverBasePaper() throws {
        let sticker = TestImages.solid(width: 80, height: 80, color: RGB(r: 200, g: 80, b: 60))
        for paper in ExportPaperStyle.allCases {
            let style = ExportCardStyle(
                background: .paper(paper),
                decoration: .none,
                aspectRatio: .square,
                showsWatermark: false
            )
            let rendered = try XCTUnwrap(StickerExportRenderer.render(sticker, style: style))
            let pixels = try XCTUnwrap(PixelReader(rendered))
            let baseR = Int((paper.baseColor.red * 255).rounded())

            // Scan a strip near the top margin (outside the sticker) and ensure pattern pixels exist.
            var foundPatternPixel = false
            for y in 8..<64 {
                for x in 8..<120 {
                    let p = pixels.pixel(x: x, y: y)
                    if abs(Int(p.r) - baseR) >= 6 {
                        foundPatternPixel = true
                        break
                    }
                }
                if foundPatternPixel { break }
            }
            XCTAssertTrue(foundPatternPixel, "Expected visible paper texture for \(paper.rawValue)")
        }
    }

    func testRendererWatermarkModifiesBottomRightCornerWhenEnabled() throws {
        let sticker = TestImages.solid(width: 160, height: 160, color: RGB(r: 60, g: 130, b: 210))
        let baseStyle = ExportCardStyle(
            background: .solid(RGBAColor(hex: 0xFDEBD2)),
            decoration: .none,
            aspectRatio: .square,
            showsWatermark: false
        )
        var watermarkStyle = baseStyle
        watermarkStyle.showsWatermark = true

        let withoutWM = try XCTUnwrap(StickerExportRenderer.render(sticker, style: baseStyle))
        let withWM = try XCTUnwrap(StickerExportRenderer.render(sticker, style: watermarkStyle))

        let pNo = try XCTUnwrap(PixelReader(withoutWM))
        let pYes = try XCTUnwrap(PixelReader(withWM))

        // Top-left corner stays identical.
        XCTAssertEqual(pNo.pixel(x: 16, y: 16), pYes.pixel(x: 16, y: 16))

        // Bottom-right region differs where "✦ Yumoji" is drawn.
        var bottomRightDiffCount = 0
        for y in (withWM.height - 80)..<(withWM.height - 8) {
            for x in (withWM.width - 180)..<(withWM.width - 8) {
                if pNo.pixel(x: x, y: y) != pYes.pixel(x: x, y: y) {
                    bottomRightDiffCount += 1
                }
            }
        }
        XCTAssertGreaterThan(bottomRightDiffCount, 20)
    }

    func testRendererDecorationsRenderAndPolaroidHasWarmWhiteBottomChin() throws {
        let sticker = TestImages.solid(width: 180, height: 180, color: RGB(r: 230, g: 110, b: 80))
        for decoration in ExportDecoration.allCases {
            let style = ExportCardStyle(
                background: .solid(RGBAColor(hex: 0x2B2623)),
                decoration: decoration,
                aspectRatio: .portrait3x4,
                showsWatermark: true
            )
            let rendered = try XCTUnwrap(StickerExportRenderer.render(sticker, style: style))
            XCTAssertEqual(rendered.width * 4, rendered.height * 3)

            if decoration == .polaroid {
                let pixels = try XCTUnwrap(PixelReader(rendered))
                // Bottom-left chin area should be warm white Polaroid paper (#FFFDF8), not dark #2B2623.
                let chinPixel = pixels.pixel(x: 40, y: rendered.height - 30)
                XCTAssertGreaterThan(chinPixel.r, 245)
                XCTAssertGreaterThan(chinPixel.g, 240)
                XCTAssertGreaterThan(chinPixel.b, 235)
            }
        }
    }

    @MainActor
    func testExportPaletteStorePersistsCardStyleCustomSwatchesAndAutoRestoresFromTransparent() {
        let suiteName = "cc.yuler.yumoji.tests.palette.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let store = ExportPaletteStore(defaults: defaults)
        XCTAssertEqual(store.selected, .paper(.warmDotGrid))
        XCTAssertEqual(store.decoration, .none)
        XCTAssertEqual(store.aspectRatio, .square)
        XCTAssertTrue(store.showsWatermark)
        XCTAssertTrue(store.customColors.isEmpty)

        // Live drag updates draft in-place instead of filling multiple slots.
        let draft1 = store.applyPickedColor(RGBAColor(hex: 0x112233), replacing: nil)
        let draft2 = store.applyPickedColor(RGBAColor(hex: 0x445566), replacing: draft1)
        XCTAssertEqual(store.customColors.map(\.hexString), ["#445566"])
        XCTAssertEqual(store.selected, .solid(draft2))

        // Selecting transparent, then picking a decoration or ratio restores the last card background.
        store.select(.transparent)
        XCTAssertEqual(store.selected, .transparent)
        store.selectDecoration(.polaroid)
        XCTAssertEqual(store.decoration, .polaroid)
        XCTAssertEqual(store.selected, .solid(draft2))

        store.select(.transparent)
        store.selectAspectRatio(.portrait3x4)
        XCTAssertEqual(store.aspectRatio, .portrait3x4)
        XCTAssertEqual(store.selected, .solid(draft2))

        store.setShowsWatermark(false)
        store.select(.transparent)
        store.setShowsWatermark(true)
        XCTAssertTrue(store.showsWatermark)
        XCTAssertEqual(store.selected, .solid(draft2))

        // Adding more distinct colors caps at maxCustomColors.
        let extraHexes: [UInt] = [0xAA1122, 0xBB2233, 0xCC3344, 0xDD4455, 0xEE5566, 0xFF6677]
        for hex in extraHexes {
            store.applyPickedColor(RGBAColor(hex: hex), replacing: nil)
        }
        XCTAssertEqual(store.customColors.count, ExportPaletteStore.maxCustomColors)
        XCTAssertEqual(store.customColors.first?.hexString, "#FF6677")

        // Reload from UserDefaults verifies persistence of all card settings.
        let restored = ExportPaletteStore(defaults: defaults)
        XCTAssertEqual(restored.customColors.map(\.hexString), store.customColors.map(\.hexString))
        XCTAssertEqual(restored.selected, .solid(RGBAColor(hex: 0xFF6677)))
        XCTAssertEqual(restored.decoration, .polaroid)
        XCTAssertEqual(restored.aspectRatio, .portrait3x4)
        XCTAssertTrue(restored.showsWatermark)

        // Removing the active custom color falls back to the default share-card background.
        restored.removeCustomColor(RGBAColor(hex: 0xFF6677))
        XCTAssertEqual(restored.selected, .defaultCard)
        XCTAssertFalse(restored.customColors.contains { $0.hexString == "#FF6677" })
    }

    private func rgbaImage(pixels: [[UInt8]]) -> CGImage? {
        let height = pixels.count
        let width = pixels[0].count / 4
        let bytes = pixels.flatMap { $0 }
        guard let provider = CGDataProvider(data: Data(bytes) as CFData) else { return nil }
        return CGImage(
            width: width,
            height: height,
            bitsPerComponent: 8,
            bitsPerPixel: 32,
            bytesPerRow: width * 4,
            space: CGColorSpace(name: CGColorSpace.sRGB)!,
            bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
            provider: provider,
            decode: nil,
            shouldInterpolate: false,
            intent: .defaultIntent
        )
    }
}
