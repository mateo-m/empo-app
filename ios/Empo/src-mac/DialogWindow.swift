// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Mateo M. Additional terms apply: see ADDITIONAL-TERMS.md.

import AppKit
import SwiftUI

extension EmpoDialog {
    /// Shows the dialog in a window of its own and returns after the
    /// answer ran. For a question of the app itself, which can come while
    /// no window is open. AppKit waits for the answer to a quit question.
    ///
    /// Call it from an event or from `RunLoop.main.perform`. From a task or
    /// a timer, the loop here blocks the main queue or that timer.
    @MainActor
    func runModal() {
        var answer: (() -> Void)?
        let window = NSWindow(
            contentRect: .zero, styleMask: [.titled, .fullSizeContentView], backing: .buffered, defer: true)
        window.title = String(localized: title)
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.isReleasedWhenClosed = false
        let view = NSHostingView(
            rootView: DialogSheet(dialog: self) {
                answer = $0
                stopModal()
            }
            .controllerFocusScope(dismiss: stopModal)
            .onGeometryChange(for: CGSize.self) {
                $0.size
            } action: { [weak window] in
                window?.setContentSize($0)
                window?.center()
            })
        view.sizingOptions = []
        view.safeAreaRegions = []
        // A hosting view that is the content view also resizes the window,
        // and adds the height of the hidden title bar.
        view.autoresizingMask = [.width, .height]
        window.contentView?.addSubview(view)
        NSApp.runModal(for: window)
        window.close()
        answer?()
    }
}

/// `NSApplication.stopModal` ends the loop at the next event, and a press
/// on a controller is not an event.
@MainActor
private func stopModal() {
    NSApp.stopModal()
    let wake = NSEvent.otherEvent(
        with: .applicationDefined, location: .zero, modifierFlags: [], timestamp: 0, windowNumber: 0,
        context: nil, subtype: 0, data1: 0, data2: 0)
    if let wake { NSApp.postEvent(wake, atStart: true) }
}
