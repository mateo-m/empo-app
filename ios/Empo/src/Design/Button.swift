// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Mateo M. Additional terms apply: see ADDITIONAL-TERMS.md.

import SwiftUI

enum ButtonSize {
    case sm, md, lg

    var horizontalPadding: CGFloat {
        switch self {
        case .sm: Spacing.md
        case .md: Spacing.xl
        case .lg: Spacing._2xl
        }
    }

    var verticalPadding: CGFloat {
        switch self {
        case .sm: Spacing.xs
        case .md: Spacing.md
        case .lg: Spacing.lg
        }
    }

    var font: Font {
        switch self {
        case .sm: .subheadline
        case .md: .body
        case .lg: .body
        }
    }
}

/// A solid glass capsule with the brand fill and white text. Use it for primary actions.
/// Pair it with `.secondary` for the supporting action.
struct PrimaryButtonStyle: PrimitiveButtonStyle {
    var size: ButtonSize = .lg
    var tint: Color = .brand

    func makeBody(configuration: Configuration) -> some View {
        ControllerFocusButton(
            configuration: configuration, look: PrimaryLook(size: size, tint: tint), ring: .capsule,
            tint: tint)
    }
}

private struct PrimaryLook: ButtonStyle {
    let size: ButtonSize
    let tint: Color
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(size.font.weight(.semibold))
            .multilineTextAlignment(.center)
            .foregroundStyle(.white)
            .padding(.horizontal, size.horizontalPadding)
            .padding(.vertical, size.verticalPadding)
            .glass(.regular.tint(tint).interactive(), in: .capsule)
            .glassPress(configuration.isPressed)
            .opacity(isEnabled ? 1 : Alpha.disabled)
            .onChange(of: configuration.isPressed) { _, pressed in
                if pressed { Haptics.tap() }
            }
    }
}

extension PrimitiveButtonStyle where Self == PrimaryButtonStyle {
    static var primary: PrimaryButtonStyle { PrimaryButtonStyle() }
    static func primary(size: ButtonSize) -> PrimaryButtonStyle { PrimaryButtonStyle(size: size) }
    static func primary(size: ButtonSize = .lg, tint: Color) -> PrimaryButtonStyle {
        PrimaryButtonStyle(size: size, tint: tint)
    }
}

/// Glass with a light brand tint and brand-colored text. Use it for supporting actions.
struct SecondaryButtonStyle: PrimitiveButtonStyle {
    var size: ButtonSize = .lg
    var tint: Color = .brand

    func makeBody(configuration: Configuration) -> some View {
        ControllerFocusButton(
            configuration: configuration, look: SecondaryLook(size: size, tint: tint), ring: .capsule,
            tint: tint)
    }
}

private struct SecondaryLook: ButtonStyle {
    let size: ButtonSize
    let tint: Color
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(size.font.weight(.medium))
            .multilineTextAlignment(.center)
            .foregroundStyle(tint)
            .padding(.horizontal, size.horizontalPadding)
            .padding(.vertical, size.verticalPadding)
            .glass(.regular.tint(tint.opacity(Alpha.brandTintBackground)).interactive(), in: .capsule)
            .glassPress(configuration.isPressed)
            .opacity(isEnabled ? 1 : Alpha.disabled)
            .onChange(of: configuration.isPressed) { _, pressed in
                if pressed { Haptics.tap() }
            }
    }
}

extension PrimitiveButtonStyle where Self == SecondaryButtonStyle {
    static var secondary: SecondaryButtonStyle { SecondaryButtonStyle() }
    static func secondary(size: ButtonSize) -> SecondaryButtonStyle { SecondaryButtonStyle(size: size) }
    static func secondary(size: ButtonSize = .lg, tint: Color) -> SecondaryButtonStyle {
        SecondaryButtonStyle(size: size, tint: tint)
    }
}

/// A scale-down press effect for tappable cards.
struct CardPressStyle: PrimitiveButtonStyle {
    var cornerRadius = Radius.md

    func makeBody(configuration: Configuration) -> some View {
        ControllerFocusButton(
            configuration: configuration, look: CardPressLook(), ring: .rounded(cornerRadius))
    }
}

private struct CardPressLook: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? PressScale.standard : 1)
            .animation(Motion.snappy, value: configuration.isPressed)
            .onChange(of: configuration.isPressed) { _, pressed in
                if pressed { Haptics.tap() }
            }
    }
}

/// A light opacity press effect for list rows.
struct ListRowPressStyle: PrimitiveButtonStyle {
    let cornerRadius: CGFloat

    func makeBody(configuration: Configuration) -> some View {
        ControllerFocusButton(
            configuration: configuration, look: ListRowPressLook(), ring: .rounded(cornerRadius))
    }
}

private struct ListRowPressLook: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .opacity(configuration.isPressed ? Alpha.textMuted : 1)
            .animation(Motion.snappy, value: configuration.isPressed)
    }
}
