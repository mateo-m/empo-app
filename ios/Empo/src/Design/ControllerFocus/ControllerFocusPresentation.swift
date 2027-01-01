// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Mateo M. Additional terms apply: see ADDITIONAL-TERMS.md.

import SwiftUI

/// Every sheet and full-screen cover opens through these, so each one is
/// a controller focus scope that B closes. A style set outside a sheet
/// does not reach its content, so the scope sets the registering styles
/// again inside it.
extension View {
    func empoSheet<Content: View>(
        isPresented: Binding<Bool>,
        onDismiss: (() -> Void)? = nil,
        @ViewBuilder content: @escaping () -> Content
    ) -> some View {
        sheet(isPresented: isPresented, onDismiss: onDismiss) {
            PresentedScope(content: content())
        }
    }

    func empoSheet<Item: Identifiable, Content: View>(
        item: Binding<Item?>,
        onDismiss: (() -> Void)? = nil,
        @ViewBuilder content: @escaping (Item) -> Content
    ) -> some View {
        sheet(item: item, onDismiss: onDismiss) { item in
            PresentedScope(content: content(item))
        }
    }

    #if os(iOS)
    func empoFullScreenCover<Content: View>(
        isPresented: Binding<Bool>,
        onDismiss: (() -> Void)? = nil,
        @ViewBuilder content: @escaping () -> Content
    ) -> some View {
        fullScreenCover(isPresented: isPresented, onDismiss: onDismiss) {
            PresentedScope(content: content())
        }
    }
    #endif
}

/// Reads `dismiss` at the root of the presentation, where it closes the
/// presentation and not a navigation stack inside it.
struct PresentedScope<Content: View>: View {
    let content: Content
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        content.controllerFocusScope { dismiss() }
    }
}
