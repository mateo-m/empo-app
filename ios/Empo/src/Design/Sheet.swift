// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Mateo M. Additional terms apply: see ADDITIONAL-TERMS.md.

import SwiftUI

/// The Empo bottom-sheet vocabulary. `StandardSheet` owns the
/// chrome every sheet used to repeat - navigation title, the
/// one-surface background, intrinsic sizing, brand tint - and the
/// `Sheet*` pieces below are the building blocks its content
/// composes. A sheet built from these cannot spell the chrome
/// wrong. The rules they encode live in the Sheets section of
/// `ios/Empo/docs/design-system.md`.
///
/// Composition works like slots: the sheet declares WHAT it
/// shows, the vocabulary decides HOW it looks.
///
/// ```swift
/// StandardSheet(title: "Saves recovered", emblem: "checkmark.seal") {
///     SheetBodyText("What happened and why.")
///     SheetCard { /* rows */ }
///     SheetFootnote("The fine print.")
/// } footer: {
///     SheetPrimaryButton("Done") { dismiss() }
/// }
/// ```

/// The icon in the sheet's top-trailing corner. Close is the safe
/// exit of the first step. On a later step the same icon is Back.
struct SheetBarAction {
    enum Symbol { case close, back }

    let label: LocalizedStringResource
    let symbol: Symbol
    let action: () -> Void

    init(_ label: LocalizedStringResource, symbol: Symbol = .close, action: @escaping () -> Void) {
        self.label = label
        self.symbol = symbol
        self.action = action
    }

    /// For text built at runtime, which has no translation key.
    @_disfavoredOverload
    init(_ label: String, symbol: Symbol = .close, action: @escaping () -> Void) {
        self.init(LocalizedStringResource(String.LocalizationValue(label)), symbol: symbol, action: action)
    }
}

/// The sheet's surface treatment.
enum SheetSurface {
    /// One opaque grouped surface across the whole sheet - title
    /// area, content, and the stretch region a pull-up reveals.
    /// The default for every library and settings sheet.
    case grouped
    /// The system's translucent material. Only for sheets that
    /// float over a running game and must keep it visible
    /// (`PlayerMoreSheet`).
    case material
}

private enum SheetMetrics {
    #if os(macOS)
    static let top = Spacing.xl
    static let iconArea: CGFloat = 28
    #else
    static let top = Spacing.xl + Spacing.md
    static let iconArea: CGFloat = 44
    #endif

    /// A full gutter under the home indicator's safe area reads as a hole.
    /// A floating iPad sheet and a device with a Home button have no safe
    /// area there.
    static func bottom(safeArea: CGFloat) -> CGFloat {
        safeArea > 0 ? Spacing.sm : Spacing.xl
    }
}

/// The standard content-sized Empo sheet.
///
/// Two title styles:
///
///   - No emblem: the title sits at the top of the content,
///     leading, with the corner icon beside it.
///   - With `emblem:`: the title joins the symbol as ONE centered
///     identity block (welcome-sheet style). The icon, when there
///     is one, floats in a top corner over that block.
///
/// A multi-step sheet swaps the title, the icon and the content in
/// one `withAnimation`, and gives the content of each step its own
/// `.transition(.sheetStep(_:))`. The detent follows the measured
/// height with the same motion, so the sheet grows and shrinks with
/// each step.
struct StandardSheet<Content: View, Footer: View>: View {
    let title: LocalizedStringResource
    /// SF Symbol name for the identity block. A nil value keeps the
    /// title leading at the top of the content.
    var emblem: String?
    var surface: SheetSurface = .grouped
    /// Optional corner icon action.
    var barAction: SheetBarAction?
    @ViewBuilder var content: Content
    /// Stays at the bottom while the content scrolls.
    @ViewBuilder var footer: Footer

    @State private var sheetSize = IntrinsicSheetSize()
    @State private var headerHeight: CGFloat = 0
    @State private var footerHeight: CGFloat = 0
    @State private var bodyHeight: CGFloat = 0
    @State private var fade = ScrollEdgeFade()
    @State private var bottomSafeArea: CGFloat = 0

    private var hasFooter: Bool { Footer.self != EmptyView.self }

    /// A sheet with a footer keeps its header and footer in place
    /// while the content scrolls. Large text on a short screen can
    /// make them too tall for that, so they then scroll too.
    private var pinsEdges: Bool {
        hasFooter && headerHeight + footerHeight <= bodyHeight / 2
    }

    var body: some View {
        switch surface {
        case .grouped:
            core.presentationBackground(Color(.systemGroupedBackground))
        case .material:
            if #available(iOS 26.0, macOS 26.0, *) {
                core
            } else {
                core.presentationBackground(.regularMaterial)
            }
        }
    }

    private var core: some View {
        VStack(spacing: 0) {
            if pinsEdges { headerBlock }
            scroller
            if pinsEdges { footerBlock }
        }
        .onGeometryChange(for: CGFloat.self) {
            $0.size.height
        } action: {
            bodyHeight = $0
        }
        .background {
            Color.clear
                .onGeometryChange(for: CGFloat.self) {
                    $0.safeAreaInsets.bottom
                } action: {
                    bottomSafeArea = $0
                }
                .ignoresSafeArea(.keyboard)
        }
        .intrinsicSheetDetent(size: $sheetSize, chromeAllowance: 0)
        .tint(.brand)
    }

    /// The scroll container does two jobs: content taller than the
    /// screen scrolls instead of clipping, and a sheet pulled past
    /// its detent keeps the content pinned to the top (a bare VStack
    /// centers in the stretched space).
    @ViewBuilder private var scroller: some View {
        let scroll = ScrollView {
            VStack(spacing: 0) {
                if !pinsEdges { headerBlock }
                contentBlock
                if !pinsEdges { footerBlock }
            }
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .top)
            // A view on its way out still takes its space until its
            // transition ends, so the visible stack is the wrong thing
            // to measure during a step change. The copy below has no
            // animation, so it is already the size of the next step
            // when the change begins.
            .background {
                VStack(spacing: 0) {
                    headerBlock
                        .onGeometryChange(for: CGFloat.self) {
                            $0.size.height
                        } action: {
                            headerHeight = $0
                        }
                    contentBlock
                    footerBlock
                        .onGeometryChange(for: CGFloat.self) {
                            $0.size.height
                        } action: {
                            footerHeight = $0
                        }
                }
                .hidden()
                .accessibilityHidden(true)
                .controllerFocusExcluded()
                .transaction { $0.animation = nil }
                .intrinsicSheetContent(size: $sheetSize)
            }
        }
        .scrollBounceBehavior(.basedOnSize)
        if hasFooter, #available(iOS 18.0, macOS 15.0, *) {
            // The content fades out under the pinned header and footer
            // only as far as it runs past them.
            scroll
                .onScrollGeometryChange(for: ScrollEdgeFade.self, of: ScrollEdgeFade.init) { _, new in
                    fade = new
                }
                .mask { ScrollEdgeFadeMask(fade: fade).ignoresSafeArea() }
        } else if hasFooter {
            scroll
        } else {
            // During a detent change UIKit sizes this view to the new
            // height at once and animates only the sheet's frame. With
            // clipping on, the scroll view cuts the old step off in one
            // frame. With it off, the sheet's moving edge does the cut.
            scroll.scrollClipDisabled()
        }
    }

    private var headerBlock: some View {
        header
            .padding(.horizontal, Spacing.xl)
            .padding(.top, SheetMetrics.top)
            .padding(.bottom, Spacing.xl)
    }

    private var contentBlock: some View {
        VStack(alignment: .leading, spacing: Spacing.xl) {
            content
        }
        .padding(.horizontal, Spacing.xl)
        .padding(.bottom, hasFooter ? 0 : SheetMetrics.bottom(safeArea: bottomSafeArea))
    }

    @ViewBuilder private var footerBlock: some View {
        if hasFooter {
            VStack(spacing: Spacing.md) {
                footer
            }
            .padding(.horizontal, Spacing.xl)
            .padding(.top, Spacing.xl)
            .padding(.bottom, SheetMetrics.bottom(safeArea: bottomSafeArea))
        }
    }

    private var step: SheetStep { barAction?.symbol == .back ? .later : .first }

    /// The title is centered. The icon trails, level with the title's
    /// first line.
    @ViewBuilder private var header: some View {
        if let emblem {
            SheetIdentityBlock(systemName: emblem, title: title)
                .overlay(alignment: .top) {
                    if let barAction { icon(barAction) }
                }
        } else {
            ZStack(alignment: .top) {
                Text(title)
                    .font(.title2.bold())
                    .foregroundStyle(.primary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
                    .padding(.horizontal, SheetMetrics.iconArea + Spacing.lg)
                    .id(String(localized: title))
                    .transition(.sheetStep(step))
                if let barAction { icon(barAction) }
            }
        }
    }

    private func icon(_ action: SheetBarAction) -> some View {
        Button(action: action.action) {
            Image(systemName: action.symbol == .close ? "xmark.circle.fill" : "chevron.left.circle.fill")
                .font(.title2)
                .foregroundStyle(.secondary)
                .contentTransition(.symbolEffect(.replace))
                // The style would draw the ring around the touch area.
                .controllerFocusable(ring: .circle, action: action.action)
                .frame(
                    width: SheetMetrics.iconArea, height: SheetMetrics.iconArea, alignment: .top
                )
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .modifier(SheetIconTaps(step: step == .first ? 0 : 1))
        .controllerFocusPriority(.last)
        .controllerFocusBack(action.symbol == .back)
        .accessibilityLabel(Text(action.label))
        .frame(maxWidth: .infinity, alignment: .trailing)
    }
}

extension StandardSheet {
    /// For text built at runtime, which has no translation key.
    @_disfavoredOverload
    init(
        title: String,
        emblem: String? = nil,
        surface: SheetSurface = .grouped,
        barAction: SheetBarAction? = nil,
        @ViewBuilder content: () -> Content,
        @ViewBuilder footer: () -> Footer
    ) {
        self.init(
            title: LocalizedStringResource(String.LocalizationValue(title)), emblem: emblem,
            surface: surface, barAction: barAction, content: content, footer: footer)
    }
}

extension StandardSheet where Footer == EmptyView {
    /// For text built at runtime, which has no translation key.
    @_disfavoredOverload
    init(
        title: String,
        emblem: String? = nil,
        surface: SheetSurface = .grouped,
        barAction: SheetBarAction? = nil,
        @ViewBuilder content: () -> Content
    ) {
        self.init(
            title: LocalizedStringResource(String.LocalizationValue(title)), emblem: emblem,
            surface: surface, barAction: barAction, content: content)
    }

    init(
        title: LocalizedStringResource,
        emblem: String? = nil,
        surface: SheetSurface = .grouped,
        barAction: SheetBarAction? = nil,
        @ViewBuilder content: () -> Content
    ) {
        self.init(
            title: title, emblem: emblem, surface: surface, barAction: barAction,
            content: content, footer: { EmptyView() })
    }
}

/// How far the content runs past each edge of a sheet's scroll view,
/// from 0 at the edge to 1 at `length` points or more.
private struct ScrollEdgeFade: Equatable {
    static let length: CGFloat = 24

    var top: CGFloat = 0
    var bottom: CGFloat = 0

    init() {}

    @available(iOS 18.0, macOS 15.0, *)
    init(_ geometry: ScrollGeometry) {
        // `visibleRect` includes the safe area insets, and
        // `containerSize` does not.
        let hiddenAbove = geometry.visibleRect.minY
        let hiddenBelow = geometry.contentSize.height - geometry.visibleRect.maxY
        top = min(max(hiddenAbove / Self.length, 0), 1)
        bottom = min(max(hiddenBelow / Self.length, 0), 1)
    }
}

/// Fades the content out at an edge only as far as it runs past that
/// edge, so the fade grows as the user scrolls.
private struct ScrollEdgeFadeMask: View {
    let fade: ScrollEdgeFade

    var body: some View {
        VStack(spacing: 0) {
            LinearGradient(
                colors: [.black.opacity(1 - fade.top), .black], startPoint: .top, endPoint: .bottom
            )
            .frame(height: ScrollEdgeFade.length)
            Rectangle()
            LinearGradient(
                colors: [.black, .black.opacity(1 - fade.bottom)], startPoint: .top, endPoint: .bottom
            )
            .frame(height: ScrollEdgeFade.length)
        }
    }
}

/// The sheet's identity: one brand-tinted symbol with the title
/// directly under it, centered as a single block, the way the
/// system's welcome sheets compose theirs. The identity block is
/// the only centered content on a sheet - everything below stays
/// leading. Rendered by `StandardSheet` when `emblem:` is set.
private struct SheetIdentityBlock: View {
    let systemName: String
    let title: LocalizedStringResource

    var body: some View {
        VStack(spacing: Spacing.lg) {
            Image(systemName: systemName)
                .font(.system(size: 48, weight: .medium))
                .foregroundStyle(Color.brand)
            Text(title)
                .font(.title2.bold())
                .foregroundStyle(.primary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity, alignment: .center)
        .padding(.top, Spacing.md)
    }
}

/// Leading-aligned explanation text under the title.
struct SheetBodyText: View {
    let text: Text

    init(_ text: Text) { self.text = text }

    init(_ text: LocalizedStringResource) { self.init(Text(text)) }

    /// For text built at runtime, which has no translation key.
    @_disfavoredOverload
    init(_ text: String) { self.init(Text(verbatim: text)) }

    /// `name` is the game or target the line talks about. It reads in
    /// the primary color and a heavier weight, so it stands out of
    /// the secondary text around it.
    init(_ text: String, naming name: String) {
        var attributed = AttributedString(text)
        for range in text.ranges(of: name) {
            guard let marked = Range(range, in: attributed) else { continue }
            attributed[marked].foregroundColor = .primary
            attributed[marked].font = .subheadline.weight(.semibold)
        }
        self.init(Text(attributed))
    }

    var body: some View {
        text
            .font(.subheadline)
            .foregroundStyle(.secondary)
            .multilineTextAlignment(.leading)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Leading-aligned fine print near the sheet's bottom.
struct SheetFootnote: View {
    let text: LocalizedStringResource

    init(_ text: LocalizedStringResource) { self.text = text }

    /// For text built at runtime, which has no translation key.
    @_disfavoredOverload
    init(_ text: String) { self.init(LocalizedStringResource(String.LocalizationValue(text))) }

    var body: some View {
        Text(text)
            .font(.footnote)
            .foregroundStyle(.secondary)
            .multilineTextAlignment(.leading)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Grouped card that hosts a sheet's rows. Destructive actions
/// get their own card, separate from the regular rows.
struct SheetCard<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        VStack(spacing: 0) {
            content
        }
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(.rect(cornerRadius: Radius.md))
        .controllerFocusCard(cornerRadius: Radius.md)
    }
}

/// Hairline separator between card rows, indented past the row's
/// leading column so it only spans the text area.
struct SheetRowSeparator: View {
    /// Width of the leading column (thumbnail or icon) the indent
    /// clears.
    var leadingColumn: CGFloat = 44

    var body: some View {
        Divider()
            .padding(.leading, Spacing.lg + leadingColumn + Spacing.lg)
    }
}

/// A card row that the person taps: an icon and a label, with the full
/// row as the hit target.
struct SheetRow: View {
    let icon: String
    let label: LocalizedStringResource
    var iconColor: Color = .primary
    var role: ButtonRole?
    let action: () -> Void

    var body: some View {
        Button(role: role, action: action) {
            HStack(spacing: Spacing.lg) {
                Image(systemName: icon)
                    .foregroundStyle(role == .destructive ? .red : iconColor)
                    .frame(width: 24)
                Text(label)
                    .foregroundStyle(role == .destructive ? .red : .primary)
                    .multilineTextAlignment(.leading)
                Spacer()
            }
            .padding(.horizontal, Spacing.lg)
            .padding(.vertical, Spacing.lg)
            .contentShape(Rectangle())
        }
    }
}

/// The sheet's one full-width primary action, at the bottom.
struct SheetPrimaryButton: View {
    let title: LocalizedStringResource
    let action: () -> Void

    init(_ title: LocalizedStringResource, action: @escaping () -> Void) {
        self.title = title
        self.action = action
    }

    /// For text built at runtime, which has no translation key.
    @_disfavoredOverload
    init(_ title: String, action: @escaping () -> Void) {
        self.init(LocalizedStringResource(String.LocalizationValue(title)), action: action)
    }

    var body: some View {
        Button(action: action) {
            Text(title).frame(maxWidth: .infinity)
        }
        .buttonStyle(PrimaryButtonStyle())
    }
}

/// The step toward a destructive answer, or any second choice that
/// needs no weight of its own. Plain text, full width, 44pt tall.
struct SheetQuietButton: View {
    let title: LocalizedStringResource
    let action: () -> Void

    init(_ title: LocalizedStringResource, action: @escaping () -> Void) {
        self.title = title
        self.action = action
    }

    /// For text built at runtime, which has no translation key.
    @_disfavoredOverload
    init(_ title: String, action: @escaping () -> Void) {
        self.init(LocalizedStringResource(String.LocalizationValue(title)), action: action)
    }

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.empoPlain)
    }
}

/// The one destructive answer of a confirmation step. Red and full
/// width. The first focus of the step goes to the Back icon.
struct SheetDestructiveButton: View {
    let title: LocalizedStringResource
    let action: () -> Void

    init(_ title: LocalizedStringResource, action: @escaping () -> Void) {
        self.title = title
        self.action = action
    }

    /// For text built at runtime, which has no translation key.
    @_disfavoredOverload
    init(_ title: String, action: @escaping () -> Void) {
        self.init(LocalizedStringResource(String.LocalizationValue(title)), action: action)
    }

    var body: some View {
        Button(role: .destructive, action: action) {
            Text(title).frame(maxWidth: .infinity)
        }
        .buttonStyle(PrimaryButtonStyle(tint: .destructive))
        .controllerFocusPriority(.destructive)
    }
}

/// Where a step sits in a multi-step sheet.
enum SheetStep { case first, later }

/// How far a step is on its way in, from 0 to 1. A step on its way in or
/// out takes no press, because the second press of a double tap would
/// answer the question that the first one brought up.
private struct SheetStepFade: ViewModifier, Animatable {
    let step: SheetStep
    /// Changes before the first frame of the animation. Without it, a quick
    /// B after A would still find the rows of the step on its way out.
    let isLeaving: Bool
    var animatableData: Double

    private var isSettled: Bool { !isLeaving && animatableData > 0.95 }

    func body(content: Content) -> some View {
        let away = 1 - animatableData
        content
            .scaleEffect(1 + (step == .first ? 0.04 : -0.04) * away)
            .blur(radius: 12 * away)
            .opacity(animatableData)
            .allowsHitTesting(isSettled)
            .controllerFocusExcluded(!isSettled)
    }
}

/// The icon takes no tap while the steps change. Back becomes Close in the
/// same place, so the second tap of a double tap would close the sheet.
private struct SheetIconTaps: ViewModifier, Animatable {
    /// 0 is the first step and 1 is a later one. SwiftUI animates it.
    var step: Double
    var animatableData: Double {
        get { step }
        set { step = newValue }
    }

    func body(content: Content) -> some View {
        content.allowsHitTesting(step == 0 || step == 1)
    }
}

extension AnyTransition {
    /// The old content blurs and fades out while the new content blurs and
    /// fades in. A later step sits behind the first one: it grows into
    /// place, and shrinks away when the user goes back.
    static func sheetStep(_ step: SheetStep) -> AnyTransition {
        .modifier(
            active: SheetStepFade(step: step, isLeaving: true, animatableData: 0),
            identity: SheetStepFade(step: step, isLeaving: false, animatableData: 1))
    }
}
