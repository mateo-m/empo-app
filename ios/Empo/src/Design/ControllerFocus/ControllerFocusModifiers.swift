// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Mateo M. Additional terms apply: see ADDITIONAL-TERMS.md.

import SwiftUI
import UIKit

/// The shape of a target's focus ring. It follows the control's own
/// shape: capsules for buttons, circles for icon buttons, rounded
/// rectangles for cards and rows.
enum ControllerFocusRing {
    case capsule
    case circle
    case rounded(CGFloat)

    static let card = ControllerFocusRing.rounded(Radius.md)

    /// How far the ring sits outside the control.
    static let outset: CGFloat = 4
    static let lineWidth: CGFloat = 3
}

private struct ControllerFocusKey: EnvironmentKey {
    static let defaultValue: ControllerFocus = MainActor.assumeIsolated { .shared }
}

extension EnvironmentValues {
    var controllerFocus: ControllerFocus {
        get { self[ControllerFocusKey.self] }
        set { self[ControllerFocusKey.self] = newValue }
    }

    @Entry fileprivate var controllerFocusScope: ControllerFocusScopeID?
    /// Set on content that is drawn but never shown, such as a copy that
    /// only measures.
    @Entry fileprivate var controllerFocusExcluded = false
    @Entry fileprivate var controllerFocusIsDefault = false
    @Entry fileprivate var controllerFocusMore: (() -> Void)?
    @Entry fileprivate var controllerFocusRingColor = Color.brand
}

extension View {
    /// Opens a scope for the root content, a sheet or a dialog. B closes
    /// it with `dismiss` when no navigation stack can pop. The scope
    /// applies the button and toggle styles that register the controls
    /// with no style of their own.
    func controllerFocusScope(dismiss: (() -> Void)? = nil) -> some View {
        modifier(ControllerFocusScopeModifier(dismiss: dismiss))
    }

    /// Makes a custom tap target reachable with a controller: A runs
    /// `action`. Buttons and toggles register through their styles.
    func controllerFocusable(ring: ControllerFocusRing = .card, action: @escaping () -> Void) -> some View {
        modifier(ControllerFocusTargetModifier(ring: ring, activate: action))
    }

    /// The control inside gets the focus when its scope first takes it.
    func controllerDefaultFocus() -> some View {
        environment(\.controllerFocusIsDefault, true)
    }

    /// What Y does on the control inside.
    func controllerFocusMore(_ action: (() -> Void)?) -> some View {
        environment(\.controllerFocusMore, action)
    }

    func controllerFocusExcluded() -> some View {
        environment(\.controllerFocusExcluded, true)
    }

    /// For controls on a brand surface, where a brand ring does not show.
    func controllerFocusRingColor(_ color: Color) -> some View {
        environment(\.controllerFocusRingColor, color)
    }
}

private struct ControllerFocusScopeModifier: ViewModifier {
    let dismiss: (() -> Void)?
    @Environment(\.controllerFocus) private var focus
    @State private var id = ControllerFocusScopeID()

    func body(content: Content) -> some View {
        content
            .buttonStyle(ControllerFocusButtonStyle())
            .toggleStyle(ControllerFocusToggleStyle())
            .environment(\.controllerFocusScope, id)
            .onAppear { focus.openScope(id, dismiss: dismiss) }
            .onDisappear { focus.closeScope(id) }
    }
}

private struct ControllerFocusTargetModifier: ViewModifier {
    let ring: ControllerFocusRing
    let activate: () -> Void
    @Environment(\.controllerFocus) private var focus
    @Environment(\.controllerFocusScope) private var scope
    @Environment(\.controllerFocusExcluded) private var excluded
    @Environment(\.controllerFocusIsDefault) private var isDefault
    @Environment(\.controllerFocusMore) private var more
    @Environment(\.isEnabled) private var isEnabled
    @State private var target = ControllerFocusTarget()

    /// The scope the target joins, or nil when it must not take focus.
    private var registration: ControllerFocusScopeID? {
        isEnabled && !excluded ? scope : nil
    }

    private var isFocused: Bool {
        focus.isActive && focus.focusedID == target.id
    }

    func body(content: Content) -> some View {
        target.activate = activate
        target.more = more
        target.isDefault = isDefault
        return
            content
            // A control inside this one has its own default and Y action.
            .environment(\.controllerFocusIsDefault, false)
            .environment(\.controllerFocusMore, nil)
            .background(ControllerFocusAnchor(target: target))
            .overlay {
                ControllerFocusRingView(ring: ring)
                    .opacity(isFocused ? 1 : 0)
                    .animation(Motion.snappy, value: isFocused)
            }
            .onAppear(perform: register)
            .onChange(of: registration) { register() }
            .onDisappear { focus.unregister(target) }
    }

    private func register() {
        if let registration {
            focus.register(target, in: registration)
        } else {
            focus.unregister(target)
        }
    }
}

/// The UIKit view a target's frame comes from.
private struct ControllerFocusAnchor: UIViewRepresentable {
    let target: ControllerFocusTarget

    func makeUIView(context: Context) -> UIView {
        let view = UIView()
        view.isUserInteractionEnabled = false
        view.isAccessibilityElement = false
        target.anchor = view
        return view
    }

    func updateUIView(_ view: UIView, context: Context) {
        target.anchor = view
    }
}

private struct ControllerFocusRingView: View {
    let ring: ControllerFocusRing
    @Environment(\.controllerFocusRingColor) private var color

    var body: some View {
        shape
            .padding(-ControllerFocusRing.outset)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }

    @ViewBuilder private var shape: some View {
        switch ring {
        case .capsule:
            Capsule().strokeBorder(color, lineWidth: ControllerFocusRing.lineWidth)
        case .circle:
            Circle().strokeBorder(color, lineWidth: ControllerFocusRing.lineWidth)
        case .rounded(let radius):
            RoundedRectangle(cornerRadius: radius + ControllerFocusRing.outset)
                .strokeBorder(color, lineWidth: ControllerFocusRing.lineWidth)
        }
    }
}

/// The style a scope gives the buttons with no style of their own.
/// `Button(configuration)` keeps the look the context gives a button
/// with the automatic style, in a list row or a toolbar.
private struct ControllerFocusButtonStyle: PrimitiveButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        Button(configuration)
            .controllerFocusable(action: configuration.trigger)
    }
}

private struct ControllerFocusToggleStyle: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        Toggle(configuration)
            .controllerFocusable { configuration.isOn.toggle() }
    }
}

/// `.plain` that a controller can focus.
struct EmpoPlainButtonStyle: PrimitiveButtonStyle {
    var ring: ControllerFocusRing = .card

    func makeBody(configuration: Configuration) -> some View {
        Button(configuration)
            .buttonStyle(.plain)
            .controllerFocusable(ring: ring, action: configuration.trigger)
    }
}

extension PrimitiveButtonStyle where Self == EmpoPlainButtonStyle {
    static var empoPlain: EmpoPlainButtonStyle { EmpoPlainButtonStyle() }
}

/// Draws `look` and registers the button with the focus engine. Each
/// design-system button style is a `PrimitiveButtonStyle` built on it.
struct ControllerFocusButton<Look: ButtonStyle>: View {
    let configuration: PrimitiveButtonStyleConfiguration
    let look: Look
    let ring: ControllerFocusRing

    var body: some View {
        Button(configuration)
            .buttonStyle(look)
            .controllerFocusable(ring: ring, action: configuration.trigger)
    }
}
