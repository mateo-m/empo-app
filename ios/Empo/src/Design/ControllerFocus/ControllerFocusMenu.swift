// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Mateo M. Additional terms apply: see ADDITIONAL-TERMS.md.

import SwiftUI

/// The system draws an open menu in a window of its own that no app can
/// drive, so a controller gets the same items in a sheet.
extension View {
    /// A on this control opens a sheet with the buttons in `items`.
    func controllerFocusMenu<Items: View>(
        _ title: String, @ViewBuilder items: @escaping () -> Items
    ) -> some View {
        modifier(ControllerFocusMenuModifier(title: title, items: items))
    }

    /// Y on the control inside opens a sheet with the buttons in `items`.
    func controllerFocusMoreMenu<Items: View>(
        _ title: String, isEnabled: Bool = true, @ViewBuilder items: @escaping () -> Items
    ) -> some View {
        modifier(ControllerFocusMoreMenuModifier(title: title, isEnabled: isEnabled, items: items))
    }

    func controllerMenuSheet<Items: View>(
        _ title: String, isPresented: Binding<Bool>, @ViewBuilder items: @escaping () -> Items
    ) -> some View {
        modifier(ControllerMenuSheetModifier(title: title, isOpen: isPresented, items: items))
    }
}

private struct ControllerFocusMenuModifier<Items: View>: ViewModifier {
    let title: String
    let items: () -> Items
    @State private var isOpen = false

    func body(content: Content) -> some View {
        content
            .controllerFocusable { isOpen = true }
            .controllerMenuSheet(title, isPresented: $isOpen, items: items)
    }
}

private struct ControllerFocusMoreMenuModifier<Items: View>: ViewModifier {
    let title: String
    let isEnabled: Bool
    let items: () -> Items
    @State private var isOpen = false

    func body(content: Content) -> some View {
        content
            .controllerFocusMore(isEnabled ? { isOpen = true } : nil)
            .controllerMenuSheet(title, isPresented: $isOpen, items: items)
    }
}

/// The chosen item runs once the sheet is gone, because it may open a
/// sheet or a dialog of its own.
private struct ControllerMenuSheetModifier<Items: View>: ViewModifier {
    let title: String
    @Binding var isOpen: Bool
    let items: () -> Items
    @State private var chosen: (() -> Void)?

    func body(content: Content) -> some View {
        content.empoSheet(isPresented: $isOpen) {
            let action = chosen
            chosen = nil
            action?()
        } content: {
            StandardSheet(
                title: LocalizedStringResource(verbatim: title),
                barAction: SheetBarAction("Close") { isOpen = false }
            ) {
                SheetCard { items() }
                    // A sheet inherits the font of the control under it.
                    .font(.body)
                    .buttonStyle(
                        ControllerMenuButtonStyle { action in
                            chosen = action
                            isOpen = false
                        })
            }
        }
    }
}

private struct ControllerMenuButtonStyle: PrimitiveButtonStyle {
    let choose: (@escaping () -> Void) -> Void

    func makeBody(configuration: Configuration) -> some View {
        Button(role: configuration.role) {
            choose(configuration.trigger)
        } label: {
            configuration.label
                .labelStyle(ControllerMenuLabelStyle())
                .foregroundStyle(configuration.role == .destructive ? .red : .primary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(Spacing.lg)
                .contentShape(Rectangle())
        }
        .buttonStyle(.empoPlain)
    }
}

private struct ControllerMenuLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: Spacing.lg) {
            configuration.icon.frame(width: 24)
            configuration.title
        }
    }
}

/// One choice of a picker in a controller menu. The sheet opens with the
/// focus on the selected one.
struct ControllerMenuOption<Label: View>: View {
    let isSelected: Bool
    let select: () -> Void
    @ViewBuilder let label: Label

    var body: some View {
        Button(action: select) {
            HStack(spacing: Spacing.lg) {
                label
                Spacer(minLength: 0)
                if isSelected {
                    Image(systemName: "checkmark")
                        .foregroundStyle(.brand)
                        .fontWeight(.semibold)
                        .accessibilityHidden(true)
                }
            }
        }
        .controllerFocusPriority(isSelected ? .first : .normal)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}
