import SwiftUI
import UIKit

enum ExportControlTab: String, CaseIterable {
    case background
    case decoration

    var labelKey: String {
        switch self {
        case .background: "export.tab.background"
        case .decoration: "export.tab.decoration"
        }
    }
}

/// Compact two-tab control card for share-card backgrounds, decorations, aspect ratio, and watermark.
@MainActor
struct ExportStyleControlsView: View {
    @Binding var activeTab: ExportControlTab
    let onOpenCustomColorPicker: (RGBAColor?) -> Void
    let onStyleMutated: () -> Void
    let colorPickerAnchor: AnyView

    @Environment(LanguageManager.self) private var lang
    @Environment(ExportPaletteStore.self) private var palette

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            headerRow

            Group {
                switch activeTab {
                case .background:
                    backgroundStrip
                case .decoration:
                    decorationStrip
                }
            }
            .frame(height: 68)

            Divider()
                .overlay(YumojiTheme.ink.opacity(0.08))

            footerBar
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 13)
        .background(YumojiTheme.card, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
    }

    // MARK: - Header

    private var headerRow: some View {
        HStack(spacing: 8) {
            HStack(spacing: 4) {
                ForEach(ExportControlTab.allCases, id: \.rawValue) { tab in
                    let isActive = activeTab == tab
                    Button {
                        withAnimation(.easeInOut(duration: 0.18)) {
                            activeTab = tab
                        }
                    } label: {
                        Text(lang.t(tab.labelKey))
                            .font(YumojiTheme.rounded(13, weight: isActive ? .semibold : .medium))
                            .foregroundStyle(isActive ? YumojiTheme.ink : YumojiTheme.inkSoft)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 5)
                            .background(
                                isActive ? YumojiTheme.card : Color.clear,
                                in: Capsule()
                            )
                            .shadow(
                                color: isActive ? YumojiTheme.shadow.opacity(0.45) : .clear,
                                radius: 3,
                                y: 1
                            )
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(3)
            .background(YumojiTheme.surfaceSecondary, in: Capsule())

            Spacer(minLength: 4)

            if activeTab == .background && !palette.customColors.isEmpty {
                Text(lang.t("export.background.custom.hint"))
                    .font(YumojiTheme.rounded(11))
                    .foregroundStyle(YumojiTheme.inkSoft)
                    .lineLimit(1)
            } else if activeTab == .decoration && palette.decoration != .none {
                Text(lang.t(palette.decoration.labelKey))
                    .font(YumojiTheme.rounded(12, weight: .medium))
                    .foregroundStyle(YumojiTheme.accent)
                    .lineLimit(1)
            }
        }
    }

    // MARK: - Background Strip

    private var backgroundStrip: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 11) {
                transparentSwatch

                stripDivider

                ForEach(ExportPaperStyle.allCases, id: \.rawValue) { paper in
                    paperSwatch(paper)
                }

                stripDivider

                customColorAddButton

                ForEach(palette.customColors, id: \.hexString) { swatch in
                    solidSwatch(swatch, removable: true)
                }

                ForEach(ExportBackgroundPresets.all, id: \.hexString) { swatch in
                    solidSwatch(swatch, removable: false)
                }

                stripDivider

                ForEach(ExportGradientPreset.allCases, id: \.rawValue) { gradient in
                    gradientSwatch(gradient)
                }
            }
            .padding(.horizontal, 2)
            .padding(.vertical, 2)
        }
    }

    private var stripDivider: some View {
        RoundedRectangle(cornerRadius: 1)
            .fill(YumojiTheme.ink.opacity(0.10))
            .frame(width: 1, height: 28)
            .padding(.bottom, 16)
    }

    private var transparentSwatch: some View {
        let isSelected = palette.selected.isTransparent
        return Button {
            palette.select(.transparent)
            onStyleMutated()
        } label: {
            swatchColumn(
                title: lang.t("export.background.transparent"),
                isSelected: isSelected
            ) {
                ExportCheckerboardView(squareSize: 6.5)
                    .frame(width: 40, height: 40)
                    .clipShape(Circle())
                    .overlay(selectionRing(isSelected: isSelected))
            }
        }
        .buttonStyle(.plain)
    }

    private func paperSwatch(_ paper: ExportPaperStyle) -> some View {
        let isSelected = palette.selected == .paper(paper)
        return Button {
            palette.select(.paper(paper))
            onStyleMutated()
        } label: {
            swatchColumn(
                title: lang.t(paper.labelKey),
                isSelected: isSelected
            ) {
                PaperSwatchIcon(paper: paper)
                    .frame(width: 40, height: 40)
                    .clipShape(Circle())
                    .overlay(selectionRing(isSelected: isSelected))
            }
        }
        .buttonStyle(.plain)
    }

    private var customColorAddButton: some View {
        Button {
            onOpenCustomColorPicker(nil)
        } label: {
            swatchColumn(
                title: lang.t("export.background.custom"),
                isSelected: false
            ) {
                Circle()
                    .fill(
                        AngularGradient(
                            colors: [.red, .orange, .yellow, .green, .blue, .purple, .red],
                            center: .center
                        )
                    )
                    .frame(width: 40, height: 40)
                    .overlay(
                        Image(systemName: "plus")
                            .font(.system(size: 15, weight: .bold))
                            .foregroundStyle(.white)
                            .shadow(color: .black.opacity(0.28), radius: 1, y: 1)
                    )
                    .overlay(
                        Circle()
                            .strokeBorder(YumojiTheme.ink.opacity(0.14), lineWidth: 1)
                    )
                    .background(colorPickerAnchor)
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(lang.t("export.background.custom"))
    }

    private func solidSwatch(_ swatch: RGBAColor, removable: Bool) -> some View {
        let isSelected = palette.selected.solidColor?.hexString == swatch.hexString
        return Button {
            palette.select(.solid(swatch))
            onStyleMutated()
        } label: {
            swatchColumn(
                title: removable ? lang.t("export.background.custom") : " ",
                isSelected: isSelected
            ) {
                Circle()
                    .fill(swatch.color)
                    .frame(width: 40, height: 40)
                    .overlay(selectionRing(isSelected: isSelected))
            }
        }
        .buttonStyle(.plain)
        .contextMenu {
            if removable {
                Button {
                    onOpenCustomColorPicker(swatch)
                } label: {
                    Label(lang.t("export.background.edit"), systemImage: "slider.horizontal.3")
                }

                Button(role: .destructive) {
                    palette.removeCustomColor(swatch)
                    onStyleMutated()
                } label: {
                    Label(lang.t("export.background.remove"), systemImage: "trash")
                }
            }
        }
    }

    private func gradientSwatch(_ gradient: ExportGradientPreset) -> some View {
        let isSelected = palette.selected == .gradient(gradient)
        return Button {
            palette.select(.gradient(gradient))
            onStyleMutated()
        } label: {
            swatchColumn(
                title: lang.t(gradient.labelKey),
                isSelected: isSelected
            ) {
                Circle()
                    .fill(
                        LinearGradient(
                            colors: [gradient.topColor.color, gradient.bottomColor.color],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .frame(width: 40, height: 40)
                    .overlay(selectionRing(isSelected: isSelected))
            }
        }
        .buttonStyle(.plain)
    }

    private func swatchColumn<Icon: View>(
        title: String,
        isSelected: Bool,
        @ViewBuilder icon: () -> Icon
    ) -> some View {
        VStack(spacing: 5) {
            icon()
            Text(title)
                .font(YumojiTheme.rounded(11, weight: isSelected ? .semibold : .regular))
                .foregroundStyle(isSelected ? YumojiTheme.accent : YumojiTheme.inkSoft)
                .lineLimit(1)
        }
    }

    private func selectionRing(isSelected: Bool) -> some View {
        Circle()
            .strokeBorder(
                isSelected ? YumojiTheme.accent : YumojiTheme.ink.opacity(0.14),
                lineWidth: isSelected ? 3 : 1
            )
    }

    // MARK: - Decoration Strip

    private var decorationStrip: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 10) {
                ForEach(ExportDecoration.allCases, id: \.rawValue) { item in
                    let isSelected = !palette.selected.isTransparent && palette.decoration == item
                    Button {
                        palette.selectDecoration(item)
                        onStyleMutated()
                    } label: {
                        VStack(spacing: 5) {
                            Image(systemName: item.systemImage)
                                .font(.system(size: 18, weight: .semibold))
                                .foregroundStyle(isSelected ? YumojiTheme.accent : YumojiTheme.ink)
                                .frame(height: 22)
                            Text(lang.t(item.labelKey))
                                .font(YumojiTheme.rounded(11, weight: isSelected ? .semibold : .medium))
                                .foregroundStyle(isSelected ? YumojiTheme.accent : YumojiTheme.inkSoft)
                                .lineLimit(1)
                        }
                        .frame(minWidth: 64)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 8)
                        .background(
                            isSelected
                                ? YumojiTheme.accent.opacity(0.12)
                                : YumojiTheme.surfaceSecondary.opacity(0.65),
                            in: RoundedRectangle(cornerRadius: 14, style: .continuous)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .strokeBorder(
                                    isSelected ? YumojiTheme.accent : YumojiTheme.ink.opacity(0.08),
                                    lineWidth: isSelected ? 2 : 1
                                )
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 2)
            .padding(.vertical, 2)
        }
    }

    // MARK: - Aspect Ratio & Watermark Bar

    private var footerBar: some View {
        let isCardMode = !palette.selected.isTransparent
        return HStack(spacing: 10) {
            HStack(spacing: 6) {
                ForEach(ExportAspectRatio.allCases, id: \.rawValue) { ratio in
                    let isActive = isCardMode && palette.aspectRatio == ratio
                    Button {
                        palette.selectAspectRatio(ratio)
                        onStyleMutated()
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: ratio == .square ? "square" : "rectangle.portrait")
                                .font(.system(size: 12, weight: .semibold))
                            Text(ratio.shortTitle)
                                .font(YumojiTheme.rounded(12, weight: .semibold))
                                .monospacedDigit()
                        }
                        .foregroundStyle(isActive ? YumojiTheme.accent : YumojiTheme.inkSoft)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(
                            isActive
                                ? YumojiTheme.accent.opacity(0.13)
                                : YumojiTheme.surfaceSecondary.opacity(0.6),
                            in: Capsule()
                        )
                        .overlay(
                            Capsule()
                                .strokeBorder(
                                    isActive ? YumojiTheme.accent : Color.clear,
                                    lineWidth: 1.5
                                )
                        )
                    }
                    .buttonStyle(.plain)
                }
            }

            Spacer(minLength: 6)

            let watermarkActive = isCardMode && palette.showsWatermark
            Button {
                let next = palette.selected.isTransparent ? true : !palette.showsWatermark
                palette.setShowsWatermark(next)
                onStyleMutated()
            } label: {
                HStack(spacing: 5) {
                    Image(
                        systemName: watermarkActive
                            ? "checkmark.circle.fill"
                            : "circle"
                    )
                    .font(.system(size: 13, weight: .semibold))
                    Text(lang.t("export.watermark.toggle"))
                        .font(YumojiTheme.rounded(12, weight: .semibold))
                        .lineLimit(1)
                }
                .foregroundStyle(watermarkActive ? YumojiTheme.accent : YumojiTheme.inkSoft)
                .padding(.horizontal, 11)
                .padding(.vertical, 6)
                .background(
                    watermarkActive
                        ? YumojiTheme.accent.opacity(0.13)
                        : YumojiTheme.surfaceSecondary.opacity(0.6),
                    in: Capsule()
                )
                .overlay(
                    Capsule()
                        .strokeBorder(
                            watermarkActive ? YumojiTheme.accent : Color.clear,
                            lineWidth: 1.5
                        )
                )
            }
            .buttonStyle(.plain)
        }
    }
}

// Color picker presenter, paper swatch icon, and checkerboard live in Views/SystemColorPickerPresenter.swift.
