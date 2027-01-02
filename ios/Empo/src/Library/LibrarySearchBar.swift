// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Mateo M. Additional terms apply: see ADDITIONAL-TERMS.md.

import SwiftUI

/// Search bar + sort + grid/list toggle shown at the top of the library.
/// Own state stays on GameLibraryView. This view only renders bindings.
/// Multi-select entry now lives in each game's context menu instead.

struct LibrarySearchBar: View {
    @Binding var searchText: String
    @Binding var showSortSheet: Bool
    var showsActions = true
    let onDisplayModeToggle: () -> Void

    var body: some View {
        HStack(spacing: Spacing.md) {
            SearchField("Search games", text: $searchText)

            if showsActions {
                LibrarySortButton(showSortSheet: $showSortSheet)
                LibraryDisplayModeButton(onToggle: onDisplayModeToggle)
            }
        }
        .padding(.horizontal)
        .padding(.bottom, Spacing.xs)
        .tint(.primary)
    }
}

struct LibrarySortButton: View {
    @Binding var showSortSheet: Bool

    var body: some View {
        IconButton("arrow.up.arrow.down", label: "Sort games", style: .outline) {
            showSortSheet = true
        }
    }
}

struct LibraryDisplayModeButton: View {
    let onToggle: () -> Void
    @Environment(\.appSettings) private var settings

    var body: some View {
        IconButton(
            settings.libraryDisplayMode == .grid ? "list.bullet" : "square.grid.2x2",
            label: settings.libraryDisplayMode == .grid ? "Switch to list" : "Switch to grid",
            style: .outline,
            contentTransition: .symbolEffect(.replace)
        ) {
            onToggle()
        }
    }
}
