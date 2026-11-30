import CoreGraphics
import SwiftUI
import UIKit

/// sRGB color value persisted for export backgrounds and custom swatches.
struct RGBAColor: Codable, Equatable, Hashable, Sendable {
    let red: Double
    let green: Double
    let blue: Double

    init(red: Double, green: Double, blue: Double) {
        self.red = min(1, max(0, red))
        self.green = min(1, max(0, green))
        self.blue = min(1, max(0, blue))
    }

    init(hex: UInt) {
        self.init(
            red: Double((hex >> 16) & 0xFF) / 255.0,
            green: Double((hex >> 8) & 0xFF) / 255.0,
            blue: Double(hex & 0xFF) / 255.0
        )
    }

    init(uiColor: UIColor) {
        var r: CGFloat = 1
        var g: CGFloat = 1
        var b: CGFloat = 1
        var a: CGFloat = 1
        if uiColor.getRed(&r, green: &g, blue: &b, alpha: &a) {
            self.init(red: Double(r), green: Double(g), blue: Double(b))
        } else if let srgb = CGColorSpace(name: CGColorSpace.sRGB),
                  let converted = uiColor.cgColor.converted(to: srgb, intent: .defaultIntent, options: nil),
                  let comps = converted.components,
                  comps.count >= 3 {
            self.init(red: Double(comps[0]), green: Double(comps[1]), blue: Double(comps[2]))
        } else {
            self.init(hex: 0xFFFFFF)
        }
    }

    init(color: Color) {
        self.init(uiColor: UIColor(color))
    }

    /// Canonical uppercase hex string (`#RRGGBB`) used for deduplication.
    var hexString: String {
        let r = Int((red * 255).rounded())
        let g = Int((green * 255).rounded())
        let b = Int((blue * 255).rounded())
        return String(format: "#%02X%02X%02X", r, g, b)
    }

    var relativeLuminance: Double {
        0.2126 * red + 0.7152 * green + 0.0722 * blue
    }

    var color: Color {
        Color(.sRGB, red: red, green: green, blue: blue, opacity: 1)
    }

    var cgColor: CGColor {
        cgColor(alpha: 1)
    }

    func cgColor(alpha: CGFloat) -> CGColor {
        let space = CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()
        let components: [CGFloat] = [CGFloat(red), CGFloat(green), CGFloat(blue), alpha]
        return CGColor(colorSpace: space, components: components) ?? UIColor.white.cgColor
    }
}

/// Notebook paper textures echoing the Yumoji sticker board aesthetic.
enum ExportPaperStyle: String, Codable, CaseIterable, Hashable, Sendable {
    case warmDotGrid
    case creamGraph

    var baseColor: RGBAColor {
        switch self {
        case .warmDotGrid: RGBAColor(hex: 0xFCF7EE)
        case .creamGraph: RGBAColor(hex: 0xF9F4EA)
        }
    }

    var patternColor: RGBAColor {
        switch self {
        case .warmDotGrid: RGBAColor(hex: 0xC4AD93)
        case .creamGraph: RGBAColor(hex: 0xDED1BE)
        }
    }

    var labelKey: String {
        switch self {
        case .warmDotGrid: "export.paper.dot_grid"
        case .creamGraph: "export.paper.graph"
        }
    }
}

/// Curated soft two-stop gradients for share cards.
enum ExportGradientPreset: String, Codable, CaseIterable, Hashable, Sendable {
    case peachGlow
    case matchaCream
    case skyBreeze
    case midnightBerry

    var topColor: RGBAColor {
        switch self {
        case .peachGlow: RGBAColor(hex: 0xFFE7D3)
        case .matchaCream: RGBAColor(hex: 0xF7F4DF)
        case .skyBreeze: RGBAColor(hex: 0xE4F2FD)
        case .midnightBerry: RGBAColor(hex: 0x3A3153)
        }
    }

    var bottomColor: RGBAColor {
        switch self {
        case .peachGlow: RGBAColor(hex: 0xF8BBAE)
        case .matchaCream: RGBAColor(hex: 0xC8E6D3)
        case .skyBreeze: RGBAColor(hex: 0xC2D9F8)
        case .midnightBerry: RGBAColor(hex: 0x1D192B)
        }
    }

    var averageLuminance: Double {
        (topColor.relativeLuminance + bottomColor.relativeLuminance) * 0.5
    }

    var labelKey: String {
        switch self {
        case .peachGlow: "export.gradient.peach"
        case .matchaCream: "export.gradient.matcha"
        case .skyBreeze: "export.gradient.sky"
        case .midnightBerry: "export.gradient.midnight"
        }
    }
}

enum ExportBackgroundOption: Codable, Equatable, Hashable, Sendable {
    case transparent
    case paper(ExportPaperStyle)
    case solid(RGBAColor)
    case gradient(ExportGradientPreset)

    static let defaultCard: ExportBackgroundOption = .paper(.warmDotGrid)

    var isTransparent: Bool {
        if case .transparent = self { return true }
        return false
    }

    var solidColor: RGBAColor? {
        if case .solid(let color) = self { return color }
        return nil
    }

    var prefersLightForeground: Bool {
        switch self {
        case .transparent:
            return false
        case .paper(let paper):
            return paper.baseColor.relativeLuminance < 0.42
        case .solid(let color):
            return color.relativeLuminance < 0.42
        case .gradient(let gradient):
            return gradient.averageLuminance < 0.42
        }
    }

    var signature: String {
        switch self {
        case .transparent: return "transparent"
        case .paper(let paper): return "paper:\(paper.rawValue)"
        case .solid(let color): return "solid:\(color.hexString)"
        case .gradient(let gradient): return "gradient:\(gradient.rawValue)"
        }
    }
}

/// Pure-vector decorative overlays applied to share cards.
enum ExportDecoration: String, Codable, CaseIterable, Hashable, Sendable {
    case none
    case polaroid
    case washiTape
    case sparkles
    case postageStamp

    var labelKey: String {
        switch self {
        case .none: "export.decoration.none"
        case .polaroid: "export.decoration.polaroid"
        case .washiTape: "export.decoration.washi_tape"
        case .sparkles: "export.decoration.sparkles"
        case .postageStamp: "export.decoration.stamp"
        }
    }

    var systemImage: String {
        switch self {
        case .none: "circle.slash"
        case .polaroid: "photo.artframe"
        case .washiTape: "bandage"
        case .sparkles: "sparkles"
        case .postageStamp: "ticket"
        }
    }
}

/// Share card canvas proportions.
enum ExportAspectRatio: String, Codable, CaseIterable, Hashable, Sendable {
    case square
    case portrait3x4

    /// Width divided by height (`1.0` for 1:1, `0.75` for 3:4).
    var widthToHeight: CGFloat {
        switch self {
        case .square: 1.0
        case .portrait3x4: 0.75
        }
    }

    var shortTitle: String {
        switch self {
        case .square: "1:1"
        case .portrait3x4: "3:4"
        }
    }

    var formatLabelKey: String {
        switch self {
        case .square: "export.format.square"
        case .portrait3x4: "export.format.portrait"
        }
    }
}

/// Complete share-card styling configuration consumed by `StickerExportRenderer`.
struct ExportCardStyle: Equatable, Hashable, Sendable {
    var background: ExportBackgroundOption
    var decoration: ExportDecoration = .none
    var aspectRatio: ExportAspectRatio = .square
    var showsWatermark: Bool = true

    init(
        background: ExportBackgroundOption = .defaultCard,
        decoration: ExportDecoration = .none,
        aspectRatio: ExportAspectRatio = .square,
        showsWatermark: Bool = true
    ) {
        self.background = background
        self.decoration = decoration
        self.aspectRatio = aspectRatio
        self.showsWatermark = showsWatermark
    }

    var isTransparent: Bool {
        background.isTransparent
    }

    var signature: String {
        if background.isTransparent {
            return "transparent"
        }
        return "\(background.signature)|dec:\(decoration.rawValue)|ratio:\(aspectRatio.rawValue)|wm:\(showsWatermark ? 1 : 0)"
    }
}

/// Curated warm, cool, and dark solid background presets for sticker export.
enum ExportBackgroundPresets {
    static let warm: [RGBAColor] = [
        RGBAColor(hex: 0xFDEBD2), // Cream Apricot
        RGBAColor(hex: 0xF9C6AD), // Peach Coral
        RGBAColor(hex: 0xFDF1B8), // Butter Lemon
    ]

    static let cool: [RGBAColor] = [
        RGBAColor(hex: 0xD6ECE2), // Sage Mint
        RGBAColor(hex: 0xD8ECFA), // Sky Mist
        RGBAColor(hex: 0xE6DDF8), // Lavender Fog
    ]

    static let dark: [RGBAColor] = [
        RGBAColor(hex: 0x2B2623), // Charcoal Ink
    ]

    static let all: [RGBAColor] = warm + cool + dark

    static func contains(_ color: RGBAColor) -> Bool {
        all.contains { $0.hexString == color.hexString }
    }
}
