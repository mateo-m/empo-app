// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Mateo M. Additional terms apply: see ADDITIONAL-TERMS.md.

import SwiftUI

/// Helpers for sheets that size themselves to the intrinsic height of
/// their content. They fall back to `.medium` while the first
/// measurement is pending. Several sheets share this pattern (image
/// sources, player menu, build info, save recovery), so the layout
/// and detent boilerplate lives here. The full sheet rules - surface,
/// anatomy, alignment, metrics - are in the Sheets section of
/// `ios/Empo/docs/design-system.md`.
struct IntrinsicSheetSize {
    var width: CGFloat = 0
    var content: CGSize = .zero

    /// The content height, or zero while the content was last laid
    /// out at a width other than the sheet's. The two widths can
    /// differ by a rounding error (402 against 402.00000000000006),
    /// and the content does not lay out again to fix it.
    var height: CGFloat {
        width > 0 && abs(content.width - width) < 1 ? content.height : 0
    }
}

extension View {
    /// Apply to the sheet's inner content. Asks the view to size
    /// itself vertically and writes the measured height into `size`.
    /// The caller controls padding so each sheet can pick its own gutter.
    func intrinsicSheetContent(size: Binding<IntrinsicSheetSize>) -> some View {
        let width = size.wrappedValue.width
        // A NavigationStack lays its content out once at zero width
        // before the sheet has a size. The text then wraps on every
        // word, and the sheet opens several times too tall and slides
        // down to its real height. The width comes from outside the
        // stack, and `IntrinsicSheetSize.height` ignores a height
        // measured at any other width.
        return
            self
            .frame(width: width > 0 ? width : nil)
            .fixedSize(horizontal: false, vertical: true)
            .onGeometryChange(for: CGSize.self) { proxy in
                proxy.size
            } action: { newSize in
                size.wrappedValue.content = newSize
            }
            .frame(maxWidth: .infinity, alignment: .top)
    }

    /// Apply to the sheet's outermost view, outside its
    /// NavigationStack. Sizes the sheet to the height that
    /// `intrinsicSheetContent(size:)` measured, plus `chromeAllowance`.
    func intrinsicSheetDetent(
        size: Binding<IntrinsicSheetSize>,
        chromeAllowance: CGFloat = 64
    ) -> some View {
        self
            .onGeometryChange(for: CGFloat.self) { proxy in
                proxy.size.width
            } action: { newWidth in
                size.wrappedValue.width = newWidth
            }
            .intrinsicSheetDetent(
                measuredHeight: size.wrappedValue.height,
                chromeAllowance: chromeAllowance
            )
    }

    /// Sizes the sheet to `measuredHeight + chromeAllowance`, or falls
    /// back to `.medium` while the first measurement is pending. Later
    /// changes animate the sheet to the new height. The default
    /// allowance covers a standard nav bar and drag indicator.
    func intrinsicSheetDetent(
        measuredHeight: CGFloat,
        chromeAllowance: CGFloat = 64
    ) -> some View {
        modifier(
            IntrinsicSheetDetent(
                height: measuredHeight > 0 ? measuredHeight + chromeAllowance : 0))
    }
}

#if os(macOS)
/// A Mac sheet takes the size of its content, and has no detents.
private struct IntrinsicSheetDetent: ViewModifier {
    let height: CGFloat

    func body(content: Content) -> some View {
        content.frame(width: 440, height: height > 0 ? min(height, 620) : nil)
    }
}
#else
/// SwiftUI's `presentationDetents` snaps to a new height. UIKit's
/// `animateChanges` moves there. The first height goes through
/// SwiftUI so the sheet presents at the right size, and every change
/// after it goes through UIKit. SwiftUI's value never changes again,
/// so it never writes over the UIKit detent.
private struct IntrinsicSheetDetent: ViewModifier {
    let height: CGFloat

    @State private var firstHeight: CGFloat = 0

    func body(content: Content) -> some View {
        content
            .presentationDetents(firstHeight > 0 ? [.height(firstHeight)] : [.medium])
            .presentationDragIndicator(.visible)
            .background(DetentAnimator(height: height, firstHeight: $firstHeight))
    }
}

private struct DetentAnimator: UIViewRepresentable {
    let height: CGFloat
    @Binding var firstHeight: CGFloat

    final class Coordinator {
        var currentHeight: CGFloat = 0
        /// The detent that SwiftUI made for `firstHeight`.
        var firstDetent: UISheetPresentationController.Detent?
    }

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIView(context: Context) -> UIView {
        let view = UIView()
        view.isUserInteractionEnabled = false
        return view
    }

    func updateUIView(_ view: UIView, context: Context) {
        guard height > 0 else { return }
        if firstHeight == 0 {
            context.coordinator.currentHeight = height
            DispatchQueue.main.async { firstHeight = height }
            return
        }
        let coordinator = context.coordinator
        guard height != coordinator.currentHeight else { return }
        coordinator.currentHeight = height
        DispatchQueue.main.async {
            guard let sheet = Self.sheet(of: view) else { return }
            if coordinator.firstDetent == nil { coordinator.firstDetent = sheet.detents.first }
            let firstDetent = coordinator.firstDetent
            let id = UISheetPresentationController.Detent.Identifier("empo-\(Int(height))")
            let detent = UISheetPresentationController.Detent.custom(identifier: id) { context in
                // iOS decides whether SwiftUI's `.height` counts the
                // bottom safe area, so this takes the difference from
                // the detent that SwiftUI made.
                height + (firstDetent?.resolvedValue(in: context) ?? firstHeight) - firstHeight
            }
            sheet.animateChanges {
                sheet.detents = [detent]
                sheet.selectedDetentIdentifier = id
            }
        }
    }

    private static func sheet(of view: UIView) -> UISheetPresentationController? {
        var responder: UIResponder? = view
        while let current = responder {
            if let controller = current as? UIViewController,
                let sheet = controller.sheetPresentationController
            {
                return sheet
            }
            responder = current.next
        }
        return nil
    }
}
#endif
