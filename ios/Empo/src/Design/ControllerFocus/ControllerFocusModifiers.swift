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
    static let outset: CGFloat = 6
    static let lineWidth: CGFloat = 3
}

/// Holds what Y does. The environment carries this object, because a
/// closure there counts as a change on each update.
@MainActor
private final class ControllerFocusMoreAction {
    var run: (() -> Void)?
}

extension EnvironmentValues {
    @Entry fileprivate var controllerFocusScope: ControllerFocusScopeID?
    /// Set on content that is drawn but never shown, such as a copy that
    /// only measures.
    @Entry fileprivate var controllerFocusExcluded = false
    @Entry fileprivate var controllerFocusMore: ControllerFocusMoreAction?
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

    /// What Y does on the control inside.
    func controllerFocusMore(_ action: (() -> Void)?) -> some View {
        modifier(ControllerFocusMoreModifier(run: action))
    }

    /// Keeps the controls inside out of reach, such as while something
    /// covers them.
    func controllerFocusExcluded(_ excluded: Bool = true) -> some View {
        transformEnvironment(\.controllerFocusExcluded) { $0 = $0 || excluded }
    }

    /// For controls on a brand surface, where a brand ring does not show.
    func controllerFocusRingColor(_ color: Color) -> some View {
        environment(\.controllerFocusRingColor, color)
    }
}

private struct ControllerFocusMoreModifier: ViewModifier {
    let run: (() -> Void)?
    @State private var action = ControllerFocusMoreAction()

    func body(content: Content) -> some View {
        action.run = run
        return content.environment(\.controllerFocusMore, action)
    }
}

private struct ControllerFocusScopeModifier: ViewModifier {
    let dismiss: (() -> Void)?
    @State private var id = ControllerFocusScopeID()
    @State private var root = ControllerFocusScopeRoot()

    func body(content: Content) -> some View {
        content
            .buttonStyle(ControllerFocusButtonStyle())
            .toggleStyle(ControllerFocusToggleStyle())
            .environment(\.controllerFocusScope, id)
            // A sheet inherits the environment of the content under it.
            .environment(\.controllerFocusExcluded, false)
            .background(ControllerFocusAnchor { root.view = $0 })
            .onAppear { ControllerFocus.shared.openScope(id, root: root, dismiss: dismiss) }
            .onDisappear { ControllerFocus.shared.closeScope(id) }
    }
}

private struct ControllerFocusTargetModifier: ViewModifier {
    let ring: ControllerFocusRing
    let activate: () -> Void
    @Environment(\.controllerFocusScope) private var scope
    @Environment(\.controllerFocusExcluded) private var excluded
    @Environment(\.controllerFocusMore) private var more
    @Environment(\.isEnabled) private var isEnabled
    @State private var target = ControllerFocusTarget()

    /// The scope the target joins, or nil when it must not take focus.
    private var registration: ControllerFocusScopeID? {
        isEnabled && !excluded ? scope : nil
    }

    private var isFocused: Bool {
        ControllerFocus.shared.isActive && ControllerFocus.shared.focusedID == target.id
    }

    func body(content: Content) -> some View {
        target.activate = activate
        target.more = more.map { more in { more.run?() } }
        return
            content
            // A control inside this one has its own Y action.
            .environment(\.controllerFocusMore, nil)
            .background(ControllerFocusAnchor { target.anchor = $0 })
            .overlay {
                // A system menu shows an invisible ring as an empty row
                // under each item.
                ZStack {
                    if isFocused {
                        ControllerFocusRingView(ring: ring)
                            .transition(.opacity)
                    }
                }
                .animation(Motion.snappy, value: isFocused)
            }
            .onAppear(perform: register)
            .onChange(of: registration) { register() }
            .onDisappear { ControllerFocus.shared.unregister(target) }
    }

    private func register() {
        if let registration {
            ControllerFocus.shared.register(target, in: registration)
        } else {
            ControllerFocus.shared.unregister(target)
        }
    }
}

/// The UIKit view that places a target or a scope on screen.
private struct ControllerFocusAnchor: UIViewRepresentable {
    let attach: (UIView) -> Void

    func makeUIView(context: Context) -> UIView {
        let view = UIView()
        view.isUserInteractionEnabled = false
        view.isAccessibilityElement = false
        attach(view)
        return view
    }

    func updateUIView(_ view: UIView, context: Context) {
        attach(view)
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

/// `.bordered` in a capsule that a controller can focus.
struct EmpoBorderedButtonStyle: PrimitiveButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        Button(configuration)
            .buttonStyle(.bordered)
            .buttonBorderShape(.capsule)
            .controllerFocusable(ring: .capsule, action: configuration.trigger)
    }
}

extension PrimitiveButtonStyle where Self == EmpoBorderedButtonStyle {
    static var empoBordered: EmpoBorderedButtonStyle { EmpoBorderedButtonStyle() }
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
