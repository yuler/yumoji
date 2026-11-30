import Foundation
import Observation

/// Persists share-card customization state (background, custom swatches, decoration, ratio, watermark).
@Observable
@MainActor
final class ExportPaletteStore {
    static let maxCustomColors = 6

    private static let selectedKey = "yumoji.export.selectedBackground"
    private static let lastCardBackgroundKey = "yumoji.export.lastCardBackground"
    private static let customColorsKey = "yumoji.export.customColors"
    private static let decorationKey = "yumoji.export.decoration"
    private static let aspectRatioKey = "yumoji.export.aspectRatio"
    private static let showsWatermarkKey = "yumoji.export.showsWatermark"

    private let defaults: UserDefaults

    private(set) var selected: ExportBackgroundOption
    private(set) var lastCardBackground: ExportBackgroundOption
    private(set) var customColors: [RGBAColor]
    private(set) var decoration: ExportDecoration
    private(set) var aspectRatio: ExportAspectRatio
    private(set) var showsWatermark: Bool

    var cardStyle: ExportCardStyle {
        ExportCardStyle(
            background: selected,
            decoration: decoration,
            aspectRatio: aspectRatio,
            showsWatermark: showsWatermark
        )
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults

        let decodedSelected: ExportBackgroundOption? = {
            guard let data = defaults.data(forKey: Self.selectedKey) else { return nil }
            return try? JSONDecoder().decode(ExportBackgroundOption.self, from: data)
        }()

        let decodedLastCard: ExportBackgroundOption? = {
            guard let data = defaults.data(forKey: Self.lastCardBackgroundKey),
                  let option = try? JSONDecoder().decode(ExportBackgroundOption.self, from: data),
                  !option.isTransparent
            else { return nil }
            return option
        }()

        let initialSelected = decodedSelected ?? .defaultCard
        self.selected = initialSelected
        if !initialSelected.isTransparent {
            self.lastCardBackground = initialSelected
        } else {
            self.lastCardBackground = decodedLastCard ?? .defaultCard
        }

        if let data = defaults.data(forKey: Self.customColorsKey),
           let decoded = try? JSONDecoder().decode([RGBAColor].self, from: data) {
            self.customColors = Array(decoded.prefix(Self.maxCustomColors))
        } else {
            self.customColors = []
        }

        if let raw = defaults.string(forKey: Self.decorationKey),
           let decoded = ExportDecoration(rawValue: raw) {
            self.decoration = decoded
        } else {
            self.decoration = .none
        }

        if let raw = defaults.string(forKey: Self.aspectRatioKey),
           let decoded = ExportAspectRatio(rawValue: raw) {
            self.aspectRatio = decoded
        } else {
            self.aspectRatio = .square
        }

        if defaults.object(forKey: Self.showsWatermarkKey) != nil {
            self.showsWatermark = defaults.bool(forKey: Self.showsWatermarkKey)
        } else {
            self.showsWatermark = true
        }
    }

    func select(_ option: ExportBackgroundOption) {
        selected = option
        if !option.isTransparent {
            lastCardBackground = option
        }
        persist()
    }

    func selectDecoration(_ next: ExportDecoration) {
        decoration = next
        if selected.isTransparent && next != .none {
            selected = lastCardBackground
        }
        persist()
    }

    func selectAspectRatio(_ next: ExportAspectRatio) {
        aspectRatio = next
        if selected.isTransparent {
            selected = lastCardBackground
        }
        persist()
    }

    func setShowsWatermark(_ enabled: Bool) {
        showsWatermark = enabled
        if selected.isTransparent && enabled {
            selected = lastCardBackground
        }
        persist()
    }

    /// Saves a color picked from the system color picker and selects it.
    /// Passing `replacing` updates the active draft swatch in-place while dragging.
    @discardableResult
    func applyPickedColor(_ color: RGBAColor, replacing previousDraft: RGBAColor? = nil) -> RGBAColor {
        if ExportBackgroundPresets.contains(color) {
            if let previousDraft {
                customColors.removeAll { $0.hexString == previousDraft.hexString }
            }
            selected = .solid(color)
            lastCardBackground = .solid(color)
            persist()
            return color
        }

        if let previousDraft,
           let index = customColors.firstIndex(where: { $0.hexString == previousDraft.hexString }) {
            customColors.remove(at: index)
        }
        customColors.removeAll { $0.hexString == color.hexString }
        customColors.insert(color, at: 0)
        if customColors.count > Self.maxCustomColors {
            customColors = Array(customColors.prefix(Self.maxCustomColors))
        }
        selected = .solid(color)
        lastCardBackground = .solid(color)
        persist()
        return color
    }

    func removeCustomColor(_ color: RGBAColor) {
        customColors.removeAll { $0.hexString == color.hexString }
        if case .solid(let current) = selected, current.hexString == color.hexString {
            selected = .defaultCard
        }
        if case .solid(let last) = lastCardBackground, last.hexString == color.hexString {
            lastCardBackground = customColors.first.map(ExportBackgroundOption.solid) ?? .defaultCard
        }
        persist()
    }

    private func persist() {
        if let selectedData = try? JSONEncoder().encode(selected) {
            defaults.set(selectedData, forKey: Self.selectedKey)
        }
        if let lastCardData = try? JSONEncoder().encode(lastCardBackground) {
            defaults.set(lastCardData, forKey: Self.lastCardBackgroundKey)
        }
        if let customData = try? JSONEncoder().encode(customColors) {
            defaults.set(customColorsData(customData), forKey: Self.customColorsKey)
        }
        defaults.set(decoration.rawValue, forKey: Self.decorationKey)
        defaults.set(aspectRatio.rawValue, forKey: Self.aspectRatioKey)
        defaults.set(showsWatermark, forKey: Self.showsWatermarkKey)
    }

    private func customColorsData(_ data: Data) -> Data { data }
}
