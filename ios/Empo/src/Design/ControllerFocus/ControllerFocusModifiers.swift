// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Mateo M. Additional terms apply: see ADDITIONAL-TERMS.md.

import SwiftUI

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
    @Entry var controllerFocusScope: ControllerFocusScopeID?
    /// Set on content that is drawn but never shown, such as a copy that
    /// only measures.
    @Entry fileprivate var controllerFocusExcluded = false
    @Entry fileprivate var controllerFocusMore: ControllerFocusMoreAction?
    @Entry fileprivate var controllerFocusPriority = ControllerFocusPriority.normal
    @Entry fileprivate var controllerFocusIsBack = false
    @Entry fileprivate var controllerFocusRingColor = Color.brand
    @Entry fileprivate var controllerFocusRingOutset = ControllerFocusRing.outset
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
    func controllerFocusable(
        ring: ControllerFocusRing = .card, onFocus: @escaping () -> Void = {}, action: @escaping () -> Void
    ) -> some View {
        modifier(ControllerFocusTargetModifier(ring: ring, activate: { _ in action() }, onFocus: onFocus))
    }

    /// What the Menu and shoulder buttons do on this screen.
    func controllerFocusShortcuts(_ shortcuts: ControllerFocusShortcuts) -> some View {
        modifier(ControllerFocusShortcutsModifier(shortcuts: shortcuts))
    }

    #if os(iOS)
    /// Makes a row of a `List` or a `Form` reachable whose press only the
    /// list itself can handle, such as a navigation link.
    func controllerFocusListRow() -> some View {
        modifier(ControllerFocusTargetModifier(ring: .card, activate: ControllerFocusPlatform.selectRow))
    }
    #endif

    /// Right and left change `value` by one step while this has the focus.
    /// `onEditingChanged` gets true at the first change and false when the
    /// focus leaves.
    func controllerFocusAdjustable(
        _ value: Binding<Double>, in range: ClosedRange<Double>, step: Double,
        onEditingChanged: @escaping (Bool) -> Void = { _ in }
    ) -> some View {
        modifier(
            ControllerFocusValueModifier(
                value: value, range: range, step: step, onEditingChanged: onEditingChanged))
    }

    /// Right and left select the next and previous option while this has
    /// the focus. A selects the next one, and after the last the first.
    func controllerFocusAdjustable<Value: Equatable>(
        _ selection: Binding<Value>, options: [Value]
    ) -> some View {
        // Reads the selection on each press, because two presses can come
        // before the next body pass.
        func select(_ next: (_ index: Int) -> Int) {
            guard !options.isEmpty else { return }
            selection.wrappedValue = options[next(options.firstIndex(of: selection.wrappedValue) ?? 0)]
        }
        return modifier(
            ControllerFocusTargetModifier(
                ring: .card,
                activate: { _ in select { ($0 + 1) % options.count } },
                adjust: { steps in select { min(max($0 + steps, 0), options.count - 1) } }))
    }

    /// Whether the controls inside get the first focus of their page.
    func controllerFocusPriority(_ priority: ControllerFocusPriority) -> some View {
        environment(\.controllerFocusPriority, priority)
    }

    /// B presses the control inside.
    func controllerFocusBack(_ isBack: Bool) -> some View {
        environment(\.controllerFocusIsBack, isBack)
    }

    /// For text with one link in it. A opens `url`.
    func controllerFocusLink(_ url: URL?) -> some View {
        modifier(ControllerFocusLinkModifier(url: url))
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

    /// For controls that fill a clipped container, which would cut off a
    /// ring around them.
    func controllerFocusRingInside() -> some View {
        environment(\.controllerFocusRingOutset, 0)
    }

    /// For a line of text between other lines, which a wider ring would
    /// cover.
    func controllerFocusRingTight() -> some View {
        environment(\.controllerFocusRingOutset, ControllerFocusRing.lineWidth)
    }
}

private struct ControllerFocusMoreModifier: ViewModifier {
    let run: (() -> Void)?
    @State private var action = ControllerFocusMoreAction()

    func body(content: Content) -> some View {
        action.run = run
        return content.environment(\.controllerFocusMore, run == nil ? nil : action)
    }
}

private struct ControllerFocusShortcutsModifier: ViewModifier {
    let shortcuts: ControllerFocusShortcuts
    @Environment(\.controllerFocusScope) private var scope

    func body(content: Content) -> some View {
        content.onAppear {
            if let scope { ControllerFocus.shared.setShortcuts(shortcuts, in: scope) }
        }
    }
}

private struct ControllerFocusLinkModifier: ViewModifier {
    let url: URL?
    @Environment(\.openURL) private var openURL

    func body(content: Content) -> some View {
        content
            .controllerFocusable { if let url { openURL(url) } }
            .controllerFocusPriority(.last)
    }
}

private struct ControllerFocusValueModifier: ViewModifier {
    @Binding var value: Double
    let range: ClosedRange<Double>
    let step: Double
    let onEditingChanged: (Bool) -> Void
    @State private var isEditing = false

    func body(content: Content) -> some View {
        content.modifier(
            ControllerFocusTargetModifier(
                ring: .card, activate: { _ in }, adjust: adjust,
                onBlur: {
                    guard isEditing else { return }
                    isEditing = false
                    onEditingChanged(false)
                }))
    }

    private func adjust(by steps: Int) {
        let current = ((value - range.lowerBound) / step).rounded()
        let stepped = range.lowerBound + (current + Double(steps)) * step
        let next = min(max(stepped, range.lowerBound), range.upperBound)
        guard next != value else { return }
        if !isEditing {
            isEditing = true
            onEditingChanged(true)
        }
        value = next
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
            // A sheet inherits the environment of the control that opened it.
            .environment(\.controllerFocusExcluded, false)
            .environment(\.controllerFocusMore, nil)
            .environment(\.controllerFocusPriority, .normal)
            .environment(\.controllerFocusRingColor, .brand)
            .environment(\.controllerFocusRingOutset, ControllerFocusRing.outset)
            .background(ControllerFocusAnchor { root.view = $0 })
            .onAppear { ControllerFocus.shared.openScope(id, root: root, dismiss: dismiss) }
            .onDisappear { ControllerFocus.shared.closeScope(id) }
    }
}

private struct ControllerFocusTargetModifier: ViewModifier {
    let ring: ControllerFocusRing
    let activate: (PlatformView) -> Void
    var adjust: ((Int) -> Void)?
    var onFocus: () -> Void = {}
    var onBlur: () -> Void = {}
    @Environment(\.controllerFocusScope) private var scope
    @Environment(\.controllerFocusExcluded) private var excluded
    @Environment(\.controllerFocusMore) private var more
    @Environment(\.controllerFocusPriority) private var priority
    @Environment(\.controllerFocusIsBack) private var isBack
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
        target.activate = { [weak target, activate] in target?.anchor.map(activate) }
        target.more = more.map { more in { more.run?() } }
        target.adjust = adjust
        target.assignedPriority = priority
        target.isBack = isBack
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
                        ControllerFocusRingView(ring: ring, showsMore: more != nil)
                            .transition(.opacity)
                    }
                }
                .animation(Motion.snappy, value: isFocused)
            }
            .onAppear(perform: register)
            .onChange(of: registration) { register() }
            .onChange(of: isFocused) { if isFocused { onFocus() } else { onBlur() } }
            .onDisappear {
                ControllerFocus.shared.unregister(target)
                onBlur()
            }
    }

    private func register() {
        if let registration {
            ControllerFocus.shared.register(target, in: registration)
        } else {
            ControllerFocus.shared.unregister(target)
        }
    }
}

private struct ControllerFocusRingView: View {
    let ring: ControllerFocusRing
    /// Y does something here.
    let showsMore: Bool
    @Environment(\.controllerFocusRingColor) private var color
    @Environment(\.controllerFocusRingOutset) private var outset

    var body: some View {
        shape
            .overlay(alignment: .topTrailing) {
                if showsMore {
                    Image(systemName: ControllerFocus.shared.symbolName(of: .y))
                        .symbolVariant(.fill)
                        .symbolRenderingMode(.palette)
                        .foregroundStyle(.white, Color.brand)
                        .font(.system(size: 22, weight: .semibold))
                        .offset(x: 5, y: -5)
                }
            }
            .padding(-outset)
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
            RoundedRectangle(cornerRadius: radius + outset)
                .strokeBorder(color, lineWidth: ControllerFocusRing.lineWidth)
        }
    }
}

/// The style a scope gives the buttons with no style of their own. The
/// automatic style keeps the look the context gives a button, in a list
/// row or a toolbar. Without it, a button in a sheet would also take the
/// style of the scope under the sheet, and register twice.
private struct ControllerFocusButtonStyle: PrimitiveButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        Button(configuration)
            .buttonStyle(.automatic)
            .controllerFocusable(action: configuration.trigger)
    }
}

private struct ControllerFocusToggleStyle: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        Toggle(configuration)
            .toggleStyle(.automatic)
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

#if os(macOS)
/// `.borderedProminent` that a controller can focus.
struct EmpoProminentButtonStyle: PrimitiveButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        Button(configuration)
            .buttonStyle(.borderedProminent)
            .controllerFocusable(ring: .capsule, action: configuration.trigger)
    }
}

extension PrimitiveButtonStyle where Self == EmpoProminentButtonStyle {
    static var empoProminent: EmpoProminentButtonStyle { EmpoProminentButtonStyle() }
}

/// `.checkbox` that a controller can focus.
struct EmpoCheckboxToggleStyle: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        Toggle(configuration)
            .toggleStyle(.checkbox)
            .controllerFocusable { configuration.isOn.toggle() }
    }
}

extension ToggleStyle where Self == EmpoCheckboxToggleStyle {
    static var empoCheckbox: EmpoCheckboxToggleStyle { EmpoCheckboxToggleStyle() }
}
#endif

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
