// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Mateo M. Additional terms apply: see ADDITIONAL-TERMS.md.

import SwiftUI

/// Shows nothing for a row that the user did not change.
struct RemoveOverrideButton: View {
    let row: BindingsCatalog.Row
    let provenance: BindingsCatalog.Provenance?
    let scope: BindingsCatalog.Scope
    @Binding var refusal: UserControlsFile.SaveRefusal?

    var body: some View {
        if provenance == .userOverride {
            Button("Reset to default", role: .destructive) {
                do throws(UserControlsFile.SaveRefusal) {
                    try BindingsCatalog.removeOverride(source: row.source, scope: scope)
                } catch {
                    refusal = error
                }
            }
        }
    }
}

extension View {
    func resetBindingsDialog(
        isPresented: Binding<Bool>,
        scope: BindingsCatalog.Scope,
        gameTitle: String?,
        refusal: Binding<UserControlsFile.SaveRefusal?>
    ) -> some View {
        empoDialog(isPresented: isPresented) {
            EmpoDialog(
                BindingsCatalog.resetTitle(scope: scope), emblem: "arrow.counterclockwise",
                message: Text(BindingsCatalog.resetMessage(scope: scope, gameTitle: gameTitle))
            ) {
                Button("Cancel", role: .cancel) {}
                Button("Reset", role: .destructive) {
                    do throws(UserControlsFile.SaveRefusal) {
                        try scope.deleteOverrides()
                    } catch {
                        refusal.wrappedValue = error
                    }
                }
            }
        }
    }

    func bindingsSaveRefusalDialog(_ refusal: Binding<UserControlsFile.SaveRefusal?>) -> some View {
        empoDialog(
            isPresented: Binding(
                get: { refusal.wrappedValue != nil },
                set: { if !$0 { refusal.wrappedValue = nil } })
        ) {
            EmpoDialog(
                "Couldn't save your buttons", emblem: "exclamationmark.triangle",
                message: refusal.wrappedValue.map { Text(BindingsCatalog.refusalMessage($0)) }
            ) {
                Button("Got it") {}
            }
        }
    }
}
