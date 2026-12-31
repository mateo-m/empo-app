// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Mateo M. Additional terms apply: see ADDITIONAL-TERMS.md.

import SwiftUI

/// Frame size for `IconButton`. Resolves to a side length in points.
/// The SF Symbol scales with it via the 0.42 ratio in `IconButton.icon`.
enum IconButtonSize {
    case sm, md, lg

    var points: CGFloat {
        switch self {
        case .sm: 32
        case .md: AppSize.toolbarButton  // 38, the default
        case .lg: 44
        }
    }
}

struct IconButton: View {
    let systemName: String
    let label: LocalizedStringResource
    let style: Style
    let size: IconButtonSize
    let tint: Color?
    let contentTransition: ContentTransition
    private let action: (() -> Void)?

    enum Style { case primary, secondary, outline }

    init(
        _ systemName: String,
        label: LocalizedStringResource,
        style: Style = .outline,
        size: IconButtonSize = .md,
        tint: Color? = nil,
        contentTransition: ContentTransition = .identity,
        action: (() -> Void)? = nil
    ) {
        self.systemName = systemName
        self.label = label
        self.style = style
        self.size = size
        self.tint = tint
        self.contentTransition = contentTransition
        self.action = action
    }

    var body: some View {
        if let action {
            Button(action: action) { icon }
                .buttonStyle(IconPressStyle())
                .accessibilityLabel(label)
        } else {
            icon
                .accessibilityLabel(label)
        }
    }

    private var foregroundColor: Color {
        if let tint { return tint }
        switch style {
        case .primary: return .white
        case .secondary: return .brand
        case .outline: return .primary.opacity(Alpha.textMuted)
        }
    }

    private var icon: some View {
        Image(systemName: systemName)
            .contentTransition(contentTransition)
            .font(.system(size: size.points * 0.42, weight: .medium))
            .foregroundStyle(foregroundColor)
            .frame(width: size.points, height: size.points)
            .background {
                if style == .outline {
                    Circle().strokeBorder(.quaternary.opacity(0.5), lineWidth: 1)
                }
            }
            .modifier(IconGlassModifier(style: style, hasAction: action != nil))
            // 44 pt minimum touch target: the small sizes render at
            // 32-38 pt, and a real finger (or a mouse tap with
            // drift) misses or cancels on the visible circle alone.
            .contentShape(Circle().inset(by: min(0, (size.points - 44) / 2)))
    }
}

private struct IconGlassModifier: ViewModifier {
    let style: IconButton.Style
    let hasAction: Bool

    func body(content: Content) -> some View {
        switch style {
        case .primary:
            content.glass(.regular.tint(.brand).interactive(), in: .circle)
        case .secondary:
            content.glass(
                .regular.tint(.brand.opacity(Alpha.brandTintBackground)).interactive(), in: .circle)
        case .outline:
            content.glass(hasAction ? .regular.interactive() : .regular, in: .circle)
        }
    }
}

private struct IconPressStyle: PrimitiveButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        ControllerFocusButton(configuration: configuration, look: IconPressLook(), ring: .circle)
    }
}

private struct IconPressLook: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .glassPress(configuration.isPressed)
            .onChange(of: configuration.isPressed) { _, pressed in
                if pressed { Haptics.tap() }
            }
    }
}
