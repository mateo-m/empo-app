// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Mateo M. Additional terms apply: see ADDITIONAL-TERMS.md.

import SwiftUI

/// The search field of every screen. `.searchable` gives a field that
/// UIKit draws, which a controller cannot focus.
struct SearchField: View {
    let prompt: LocalizedStringResource
    @Binding var text: String

    init(_ prompt: LocalizedStringResource, text: Binding<String>) {
        self.prompt = prompt
        _text = text
    }

    var body: some View {
        HStack(spacing: Spacing.md) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(.secondary)
            TextField(text: $text) { Text(prompt) }
                .textFieldStyle(.plain)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)
            if !text.isEmpty {
                Button {
                    text = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(.primary)
                }
                // In a list row, the automatic style makes the whole row
                // press the button.
                .buttonStyle(EmpoPlainButtonStyle(ring: .circle))
                .accessibilityLabel("Clear search")
            }
        }
        .padding(.horizontal, Spacing.lg)
        .frame(height: 44)
        .tint(.primary)
        .glass(.regular.interactive(), in: .capsule)
        .controllerKeyboard(prompt, text: $text, ring: .capsule)
    }
}
