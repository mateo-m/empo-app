// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Mateo M. Additional terms apply: see ADDITIONAL-TERMS.md.

import SwiftUI

/// A system keyboard takes no controller input, so a controller types on a
/// keyboard of Empo's own, in a sheet.
extension View {
    /// A on this text field opens the controller keyboard. Each key
    /// changes `text` at once, and the text stays when the keyboard
    /// closes. A touch or a click on the field still works as usual.
    func controllerKeyboard(
        _ title: LocalizedStringResource, text: Binding<String>, kind: ControllerKeyboardKind = .text,
        ring: ControllerFocusRing = .card, onDismiss: (() -> Void)? = nil
    ) -> some View {
        modifier(
            ControllerKeyboardFieldModifier(
                title: title, text: text, kind: kind, ring: ring, onDismiss: onDismiss))
    }

    /// For a control that is not a text field.
    func controllerKeyboard(
        _ title: LocalizedStringResource, isPresented: Binding<Bool>, text: Binding<String>,
        kind: ControllerKeyboardKind = .text, onDismiss: (() -> Void)? = nil
    ) -> some View {
        empoSheet(isPresented: isPresented, onDismiss: onDismiss) {
            ControllerKeyboard(title: title, kind: kind, text: text)
        }
    }
}

private struct ControllerKeyboardFieldModifier: ViewModifier {
    let title: LocalizedStringResource
    @Binding var text: String
    let kind: ControllerKeyboardKind
    let ring: ControllerFocusRing
    let onDismiss: (() -> Void)?
    @State private var isOpen = false

    func body(content: Content) -> some View {
        content
            .controllerFocusable(ring: ring) {
                ControllerFocusPlatform.closeSystemKeyboard()
                isOpen = true
            }
            .controllerKeyboard(title, isPresented: $isOpen, text: $text, kind: kind, onDismiss: onDismiss)
    }
}

private struct ControllerKeyboard: View {
    let title: LocalizedStringResource
    let kind: ControllerKeyboardKind
    @Binding var text: String
    @State private var typed: ControllerKeyboardText
    @State private var isHidden: Bool
    @Environment(\.dismiss) private var dismiss
    @Environment(\.controllerFocusScope) private var scope
    @Environment(\.verticalSizeClass) private var verticalSizeClass

    init(title: LocalizedStringResource, kind: ControllerKeyboardKind, text: Binding<String>) {
        self.title = title
        self.kind = kind
        _text = text
        _typed = State(initialValue: ControllerKeyboardText(text.wrappedValue, kind: kind))
        _isHidden = State(initialValue: kind == .secret)
    }

    private var keyHeight: CGFloat { verticalSizeClass == .compact ? 36 : 44 }

    var body: some View {
        StandardSheet(title: title, barAction: SheetBarAction("Close") { dismiss() }) {
            HStack(spacing: Spacing.md) {
                ControllerKeyboardField(title: title, typed: typed, isHidden: isHidden)
                if kind == .secret {
                    IconButton(
                        isHidden ? "eye" : "eye.slash", label: isHidden ? "Show text" : "Hide text",
                        size: .lg
                    ) { isHidden.toggle() }
                }
            }
            VStack(spacing: Spacing.sm) {
                // The position names a key, so the focus stays in its place
                // when the letters change to symbols.
                ForEach(Array(typed.rows.enumerated()), id: \.offset) { _, row in
                    HStack(spacing: Spacing.sm) {
                        ForEach(Array(row.enumerated()), id: \.offset) { _, key in
                            Button(key) { insert(key) }
                                .controllerFocusPriority(key.lowercased() == "g" ? .first : .normal)
                        }
                    }
                }
                HStack(spacing: Spacing.sm) {
                    shortcut(
                        .shift, button: .leftTrigger, label: "Shift key",
                        icon: typed.shift == .locked
                            ? "capslock.fill" : typed.shift == .once ? "shift.fill" : "shift"
                    )
                    .accessibilityAddTraits(typed.shift == .off ? [] : .isSelected)
                    shortcut(
                        .symbols, button: .rightTrigger, label: typed.showsSymbols ? "Letters" : "Symbols",
                        icon: typed.showsSymbols ? "abc" : "textformat.123")
                    shortcut(.space, button: .y, label: "Space", icon: "space")
                    shortcut(.delete, button: .x, label: "Delete", icon: "delete.left")
                    shortcut(.done, button: .menu, label: "Done", icon: "checkmark")
                }
                if kind == .address { Button("https://" as String) { insert("https://") } }
            }
            .buttonStyle(ControllerKeyStyle(height: keyHeight))
            // Ten keys fit side by side on a narrow iPhone up to this size.
            .dynamicTypeSize(...DynamicTypeSize.xLarge)
        }
        .onAppear {
            guard let scope else { return }
            ControllerFocus.shared.setKeyboard(perform, in: scope)
        }
    }

    private func shortcut(
        _ shortcut: ControllerKeyboardShortcut, button: PadButton, label: LocalizedStringResource,
        icon: String
    ) -> some View {
        Button {
            perform(shortcut)
        } label: {
            HStack(spacing: Spacing.sm) {
                Image(systemName: ControllerFocus.shared.symbolName(of: button))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                Image(systemName: icon)
            }
        }
        .accessibilityLabel(Text(label))
    }

    private func insert(_ key: String) {
        typed.insert(key)
        text = typed.text
    }

    private func perform(_ shortcut: ControllerKeyboardShortcut) {
        typed.perform(shortcut)
        if text != typed.text { text = typed.text }
        if shortcut == .done { dismiss() }
    }
}

/// The typed text with its caret, which stays in view in a long text.
private struct ControllerKeyboardField: View {
    let title: LocalizedStringResource
    let typed: ControllerKeyboardText
    let isHidden: Bool

    var body: some View {
        HStack(spacing: Spacing.md) {
            hint(.leftShoulder)
            ScrollViewReader { scroll in
                ScrollView(.horizontal) {
                    HStack(spacing: 0) {
                        Text(verbatim: shown(typed.characters[..<typed.caret]))
                        Capsule().fill(Color.brand).frame(width: 2, height: 22).id("caret")
                        Text(verbatim: shown(typed.characters[typed.caret...]))
                    }
                    .font(.body)
                    .padding(.horizontal, Spacing.xxs)
                }
                .scrollIndicators(.hidden)
                .onChange(of: typed.caret, initial: true) { scroll.scrollTo("caret") }
                // Letters are wider than the dots of a hidden password.
                .onChange(of: isHidden) { scroll.scrollTo("caret") }
            }
            hint(.rightShoulder)
        }
        .padding(.horizontal, Spacing.lg)
        .frame(minHeight: 44)
        .background(Color(.secondarySystemGroupedBackground), in: .rect(cornerRadius: Radius.md))
        .accessibilityElement()
        .accessibilityLabel(Text(title))
        .accessibilityValue(Text(verbatim: shown(typed.characters[...])))
    }

    private func shown(_ characters: ArraySlice<Character>) -> String {
        isHidden ? String(repeating: "•", count: characters.count) : String(characters)
    }

    /// The button that moves the caret to this side.
    private func hint(_ button: PadButton) -> some View {
        Image(systemName: ControllerFocus.shared.symbolName(of: button))
            .font(.subheadline)
            .foregroundStyle(.secondary)
    }
}

private struct ControllerKeyStyle: PrimitiveButtonStyle {
    let height: CGFloat

    func makeBody(configuration: Configuration) -> some View {
        Button {
            configuration.trigger()
        } label: {
            configuration.label
                .font(.title3)
                .foregroundStyle(.primary)
                .frame(maxWidth: .infinity, minHeight: height)
                .background(Color(.secondarySystemGroupedBackground), in: .rect(cornerRadius: Radius.sm))
                .contentShape(Rectangle())
        }
        .buttonStyle(EmpoPlainButtonStyle(ring: .rounded(Radius.sm)))
        .controllerFocusRingInside()
    }
}
