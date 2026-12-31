// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Mateo M. Additional terms apply: see ADDITIONAL-TERMS.md.

import SwiftUI

@MainActor
@Observable
final class PressedRowHighlight {
    private(set) var rowID: String?
    fileprivate private(set) var scrollTarget: String?
    @ObservationIgnored private var clear: Task<Void, Never>?

    /// `scrolls` is false for a press that also moves the focus through
    /// the list, so the two do not pull it apart.
    func flash(_ rowID: String, scrolls: Bool = true) {
        self.rowID = rowID
        scrollTarget = scrolls ? rowID : nil
        clear?.cancel()
        clear = Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(600))
            guard !Task.isCancelled else { return }
            self.rowID = nil
            scrollTarget = nil
        }
    }

    func background(for rowID: String) -> Color? {
        self.rowID == rowID ? Color.brand.opacity(0.15) : nil
    }
}

extension View {
    /// Scrolls to the row of each press. Each row needs `.id(row.id)`.
    func scrollsToPressedRow(_ highlight: PressedRowHighlight, with proxy: ScrollViewProxy) -> some View {
        onChange(of: highlight.scrollTarget) { _, row in
            guard let row else { return }
            withAnimation(Motion.snappy) {
                proxy.scrollTo(row, anchor: .center)
            }
        }
    }
}
