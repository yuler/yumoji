import CoreGraphics
import SwiftUI
import UIKit

/// Export & share preview sheet with WYSIWYG card preview, backgrounds, hand-crafted overlays,
/// aspect ratio toggle, watermark switch, and native `UIColorPickerViewController` custom swatches.
/// Swatch strips, decoration controls, and color picker presenter live in `Views/ExportStyleControlsView.swift`.
@MainActor
struct StickerExportSheet: View {
    let stickerImage: UIImage
    var saver: any StickerLibrarySaving = PhotoLibraryStickerSaver()

    @Environment(\.dismiss) private var dismiss
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(LanguageManager.self) private var lang
    @Environment(ExportPaletteStore.self) private var palette

    @State private var activeTab: ExportControlTab = .background
    @State private var isShowingColorPicker = false
    @State private var pickerInitialColor: RGBAColor = ExportBackgroundPresets.warm[0]
    @State private var draftPickedColor: RGBAColor?
    @State private var previewImage: UIImage?
    @State private var previewSignature: String?
    @State private var isSaving = false
    @State private var savedSignature: String?
    @State private var alert: ExportSaveAlert?

    private static let previewMaxDimension = 960

    var body: some View {
        NavigationStack {
            VStack(spacing: 14) {
                previewSection
                    .frame(maxWidth: .infinity, maxHeight: .infinity)

                ExportStyleControlsView(
                    activeTab: $activeTab,
                    onOpenCustomColorPicker: { editingSwatch in
                        openCustomColorPicker(editing: editingSwatch)
                    },
                    onStyleMutated: {
                        draftPickedColor = nil
                        savedSignature = nil
                        refreshPreviewIfNeeded()
                    },
                    colorPickerAnchor: AnyView(
                        SystemColorPickerPresenter(
                            isPresented: $isShowingColorPicker,
                            initialColor: pickerInitialColor,
                            onSelectColor: { picked in
                                draftPickedColor = palette.applyPickedColor(picked, replacing: draftPickedColor)
                                savedSignature = nil
                                refreshPreviewIfNeeded()
                            }
                        )
                    )
                )

                actionButtons
            }
            .frame(maxWidth: 520)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .padding(.horizontal, 20)
            .padding(.top, 8)
            .padding(.bottom, 16)
            .background(YumojiTheme.cream.ignoresSafeArea())
            .navigationTitle(lang.t("export.title"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(YumojiTheme.cream, for: .navigationBar)
            .toolbarBackground(.visible, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(lang.t("export.done")) {
                        dismiss()
                    }
                    .fontWeight(.semibold)
                }
            }
        }
        .tint(YumojiTheme.accent)
        .onAppear {
            refreshPreviewIfNeeded()
        }
        .onChange(of: isShowingColorPicker) { _, showing in
            if !showing {
                draftPickedColor = nil
            }
        }
        .alert(item: $alert) { current in
            switch current {
            case .denied:
                Alert(
                    title: Text(lang.t("result.save.denied.title")),
                    message: Text(lang.t("result.save.denied.message")),
                    primaryButton: .default(Text(lang.t("result.save.denied.settings"))) {
                        if let url = URL(string: UIApplication.openSettingsURLString) {
                            UIApplication.shared.open(url)
                        }
                    },
                    secondaryButton: .cancel(Text(lang.t("result.save.dismiss")))
                )
            case .failed:
                Alert(
                    title: Text(lang.t("result.save.failed.title")),
                    message: Text(lang.t("result.save.failed.message")),
                    dismissButton: .default(Text(lang.t("result.save.dismiss")))
                )
            }
        }
    }

    // MARK: - WYSIWYG Preview

    private var previewAspectRatio: CGFloat {
        if palette.cardStyle.isTransparent {
            return 1.0
        }
        return palette.aspectRatio.widthToHeight
    }

    private var previewSection: some View {
        VStack(spacing: 8) {
            ZStack {
                if palette.cardStyle.isTransparent {
                    ExportCheckerboardView()
                    Image(uiImage: stickerImage)
                        .resizable()
                        .scaledToFit()
                        .padding(24)
                        .shadow(color: YumojiTheme.shadow, radius: 8, y: 4)
                } else if let previewImage {
                    Image(uiImage: previewImage)
                        .resizable()
                        .interpolation(.high)
                        .scaledToFit()
                } else {
                    YumojiTheme.card
                    ProgressView()
                        .tint(YumojiTheme.inkSoft)
                }
            }
            .aspectRatio(previewAspectRatio, contentMode: .fit)
            .frame(maxWidth: horizontalSizeClass == .regular ? 340 : 300)
            .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
            .shadow(color: YumojiTheme.shadow.opacity(0.55), radius: 12, y: 5)
            .overlay(
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .strokeBorder(YumojiTheme.ink.opacity(0.08), lineWidth: 1)
            )
            .animation(.easeInOut(duration: 0.2), value: previewAspectRatio)

            Text(formatSummaryText)
                .font(YumojiTheme.rounded(12, weight: .medium))
                .foregroundStyle(YumojiTheme.inkSoft)
                .lineLimit(1)
        }
        .frame(minHeight: 150)
    }

    private var formatSummaryText: String {
        if palette.cardStyle.isTransparent {
            return lang.t("export.format.transparent")
        }
        return lang.t(palette.aspectRatio.formatLabelKey)
    }

    private func openCustomColorPicker(editing swatch: RGBAColor?) {
        if let swatch {
            pickerInitialColor = swatch
            draftPickedColor = swatch
        } else {
            pickerInitialColor = palette.selected.solidColor
                ?? palette.customColors.first
                ?? ExportBackgroundPresets.warm[0]
            draftPickedColor = nil
        }
        isShowingColorPicker = true
    }

    private func refreshPreviewIfNeeded() {
        let style = palette.cardStyle
        let signature = style.signature
        if style.isTransparent {
            previewSignature = signature
            previewImage = nil
            return
        }
        guard previewSignature != signature || previewImage == nil else { return }
        guard let cg = stickerImage.cgImage,
              let rendered = StickerExportRenderer.render(
                  cg,
                  style: style,
                  maxDimensionOverride: Self.previewMaxDimension
              )
        else { return }
        previewSignature = signature
        previewImage = UIImage(cgImage: rendered)
    }

    // MARK: - Actions

    private var currentSignature: String {
        palette.cardStyle.signature
    }

    private var isSavedForCurrentSelection: Bool {
        savedSignature == currentSignature
    }

    private var sharePreviewImage: UIImage {
        if !palette.cardStyle.isTransparent, let previewImage {
            return previewImage
        }
        return stickerImage
    }

    private var actionButtons: some View {
        HStack(spacing: 12) {
            Button {
                Task { await saveToPhotos() }
            } label: {
                exportLabel(
                    isSavedForCurrentSelection ? lang.t("result.downloaded") : lang.t("result.download"),
                    systemImage: isSavedForCurrentSelection ? "checkmark" : "square.and.arrow.down",
                    filled: true,
                    showsProgress: isSaving
                )
            }
            .disabled(isSaving)
            .buttonStyle(.plain)
            .frame(maxWidth: .infinity)

            if let cg = stickerImage.cgImage {
                ShareLink(
                    item: StickerPNGFile(sticker: cg, style: palette.cardStyle),
                    preview: SharePreview(
                        lang.t("result.share.preview"),
                        image: Image(uiImage: sharePreviewImage)
                    )
                ) {
                    exportLabel(
                        lang.t("result.share"),
                        systemImage: "square.and.arrow.up",
                        filled: false,
                        showsProgress: false
                    )
                }
                .buttonStyle(.plain)
                .frame(maxWidth: .infinity)
            }
        }
    }

    private func saveToPhotos() async {
        guard !isSaving else { return }
        let style = palette.cardStyle
        let signature = style.signature
        guard let cg = stickerImage.cgImage,
              let rendered = StickerExportRenderer.render(cg, style: style),
              let data = StickerPNG.data(from: rendered)
        else {
            alert = .failed
            return
        }
        isSaving = true
        defer { isSaving = false }
        do {
            try await saver.savePNG(data)
            savedSignature = signature
        } catch StickerSaveError.denied {
            alert = .denied
        } catch {
            alert = .failed
        }
    }

    private func exportLabel(
        _ title: String,
        systemImage: String,
        filled: Bool,
        showsProgress: Bool
    ) -> some View {
        HStack(spacing: 6) {
            if showsProgress {
                ProgressView()
                    .tint(filled ? Color.white : YumojiTheme.accent)
            } else {
                Image(systemName: systemImage)
            }
            Text(title)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
        .font(YumojiTheme.rounded(16, weight: .semibold))
        .foregroundStyle(filled ? Color.white : YumojiTheme.accent)
        .frame(maxWidth: .infinity)
        .padding(.vertical, 14)
        .background(
            filled ? YumojiTheme.accent : YumojiTheme.card,
            in: RoundedRectangle(cornerRadius: 18, style: .continuous)
        )
    }
}

private enum ExportSaveAlert: Identifiable {
    case denied
    case failed

    var id: String {
        switch self {
        case .denied: "denied"
        case .failed: "failed"
        }
    }
}
