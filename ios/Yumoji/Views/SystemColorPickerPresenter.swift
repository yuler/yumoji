import SwiftUI
import UIKit

/// Presents `UIColorPickerViewController` directly from UIKit so tapping the custom button
/// works reliably inside `ScrollView` and modal sheets on both iPhone and iPad.
@MainActor
struct SystemColorPickerPresenter: UIViewControllerRepresentable {
    @Binding var isPresented: Bool
    let initialColor: RGBAColor
    let onSelectColor: (RGBAColor) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(parent: self)
    }

    func makeUIViewController(context: Context) -> UIViewController {
        let controller = UIViewController()
        controller.view.backgroundColor = .clear
        controller.view.isUserInteractionEnabled = false
        return controller
    }

    func updateUIViewController(_ uiViewController: UIViewController, context: Context) {
        context.coordinator.parent = self
        if isPresented {
            context.coordinator.presentIfNeeded(from: uiViewController, initialColor: initialColor)
        }
    }

    @MainActor
    final class Coordinator: NSObject, UIColorPickerViewControllerDelegate, UIAdaptivePresentationControllerDelegate {
        var parent: SystemColorPickerPresenter
        private weak var activePicker: UIColorPickerViewController?
        private var isAttemptingPresentation = false

        init(parent: SystemColorPickerPresenter) {
            self.parent = parent
        }

        func presentIfNeeded(from anchor: UIViewController, initialColor: RGBAColor, retryCount: Int = 0) {
            guard parent.isPresented, activePicker == nil, !isAttemptingPresentation else { return }
            isAttemptingPresentation = true

            guard anchor.view.window != nil else {
                isAttemptingPresentation = false
                retryLater(from: anchor, initialColor: initialColor, retryCount: retryCount)
                return
            }

            // Wait briefly if a context menu preview is still finishing its dismissal animation.
            if let existing = topPresenter(startingAt: anchor), existing.isBeingDismissed {
                isAttemptingPresentation = false
                retryLater(from: anchor, initialColor: initialColor, retryCount: retryCount)
                return
            }

            let picker = UIColorPickerViewController()
            picker.supportsAlpha = false
            picker.selectedColor = UIColor(
                red: CGFloat(initialColor.red),
                green: CGFloat(initialColor.green),
                blue: CGFloat(initialColor.blue),
                alpha: 1
            )
            picker.delegate = self
            picker.presentationController?.delegate = self

            if let popover = picker.popoverPresentationController {
                popover.sourceView = anchor.view
                popover.sourceRect = anchor.view.bounds
                popover.permittedArrowDirections = [.down, .up]
            }

            activePicker = picker
            isAttemptingPresentation = false
            anchor.present(picker, animated: true)
        }

        private func retryLater(from anchor: UIViewController, initialColor: RGBAColor, retryCount: Int) {
            guard retryCount < 6 else {
                parent.isPresented = false
                return
            }
            Task { @MainActor [weak self, weak anchor] in
                try? await Task.sleep(for: .milliseconds(100))
                guard let self, let anchor, self.parent.isPresented else { return }
                self.presentIfNeeded(from: anchor, initialColor: initialColor, retryCount: retryCount + 1)
            }
        }

        private func topPresenter(startingAt vc: UIViewController) -> UIViewController? {
            var root: UIViewController = vc
            while let parent = root.parent {
                root = parent
            }
            return root.presentedViewController
        }

        func colorPickerViewController(
            _ viewController: UIColorPickerViewController,
            didSelect color: UIColor,
            continuously: Bool
        ) {
            parent.onSelectColor(RGBAColor(uiColor: color))
        }

        func colorPickerViewControllerDidFinish(_ viewController: UIColorPickerViewController) {
            activePicker = nil
            parent.isPresented = false
        }

        func presentationControllerDidDismiss(_ presentationController: UIPresentationController) {
            activePicker = nil
            parent.isPresented = false
        }
    }
}

/// Miniature preview swatch for dot-grid and graph notebook paper options.
struct PaperSwatchIcon: View {
    let paper: ExportPaperStyle

    var body: some View {
        Canvas { context, size in
            context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(paper.baseColor.color))
            switch paper {
            case .warmDotGrid:
                let step: CGFloat = 8
                for row in 1...4 {
                    for col in 1...4 {
                        let rect = CGRect(
                            x: CGFloat(col) * step - 1.1,
                            y: CGFloat(row) * step - 1.1,
                            width: 2.2,
                            height: 2.2
                        )
                        context.fill(Path(ellipseIn: rect), with: .color(paper.patternColor.color.opacity(0.85)))
                    }
                }
            case .creamGraph:
                let step: CGFloat = 9
                var grid = Path()
                for i in 1...4 {
                    let pos = CGFloat(i) * step - 2
                    grid.move(to: CGPoint(x: pos, y: 0))
                    grid.addLine(to: CGPoint(x: pos, y: size.height))
                    grid.move(to: CGPoint(x: 0, y: pos))
                    grid.addLine(to: CGPoint(x: size.width, y: pos))
                }
                context.stroke(grid, with: .color(paper.patternColor.color.opacity(0.95)), lineWidth: 1)
            }
        }
    }
}

/// Subtle light/dark checkerboard indicating transparency in the export preview.
struct ExportCheckerboardView: View {
    var squareSize: CGFloat = 14

    var body: some View {
        Canvas { context, size in
            let cols = Int(ceil(size.width / squareSize))
            let rows = Int(ceil(size.height / squareSize))
            let light = YumojiTheme.card
            let dark = YumojiTheme.surfaceSecondary
            for row in 0..<rows {
                for col in 0..<cols {
                    let rect = CGRect(
                        x: CGFloat(col) * squareSize,
                        y: CGFloat(row) * squareSize,
                        width: squareSize,
                        height: squareSize
                    )
                    context.fill(Path(rect), with: .color((row + col).isMultiple(of: 2) ? light : dark))
                }
            }
        }
    }
}
