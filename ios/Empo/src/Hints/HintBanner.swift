// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Mateo M. Additional terms apply: see ADDITIONAL-TERMS.md.

import SwiftUI

struct HintBanner: View {
    let hint: Hint
    @Environment(\.hintStore) private var store

    @State private var showDetail = false

    var body: some View {
        HStack(spacing: Spacing.md) {
            Image(systemName: hint.icon)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.brand)

            Text(hint.excerpt)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.brand)
                .frame(maxWidth: .infinity, alignment: .leading)

            if hint.hasDetail {
                Button("Show details") { showDetail = true }
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.brand)
            }

            if hint.isDismissable {
                Button {
                    withAnimation(Motion.standard) {
                        store.dismiss(hint)
                    }
                } label: {
                    Image(systemName: "xmark")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.brand.opacity(0.6))
                        .frame(width: 20, height: 20)
                        .frame(minWidth: 44, minHeight: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(EmpoPlainButtonStyle(ring: .circle))
                .controllerFocusRingOutset(.zero)
                .accessibilityLabel("Dismiss hint")
            }
        }
        .padding(.horizontal, Spacing.xl)
        .padding(.vertical, Spacing.lg)
        .background(Color.brand.opacity(0.1))
        .clipShape(RoundedRectangle(cornerRadius: Radius.md))
        .empoSheet(isPresented: $showDetail) {
            if let description = hint.description {
                HintDetailSheet(
                    icon: hint.icon,
                    excerpt: hint.excerpt,
                    description: description
                )
            }
        }
    }
}

private struct HintDetailSheet: View {
    let icon: String
    let excerpt: LocalizedStringResource
    let description: LocalizedStringResource
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        StandardSheet(title: "Tip", emblem: icon) {
            Text(excerpt)
                .font(.subheadline.weight(.semibold))
                .frame(maxWidth: .infinity, alignment: .leading)

            Text(description)
                .font(.body)
                .foregroundStyle(.primary)
                .frame(maxWidth: .infinity, alignment: .leading)
        } footer: {
            SheetPrimaryButton("Done") { dismiss() }
        }
    }
}
