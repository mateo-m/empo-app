// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Mateo M. Additional terms apply: see ADDITIONAL-TERMS.md.

import GameProbe
import SwiftUI

/// The menu over a running game. Quit asks again in a second step.
struct PlayerMoreSheet: View {
    let gameTitle: String?
    @Binding var showDebugOverlay: Bool
    @Binding var fastForwardActive: Bool
    let fastForwardMultiplier: Int?
    let showControllerRemap: Bool
    let onControllerRemap: () -> Void
    let onLayoutProfile: () -> Void
    let onPause: () -> Void
    /// Nil hides the Quit row, for a game that can't end without
    /// closing Empo.
    let onQuit: (() -> Void)?
    /// Nil hides the Show cheats row, for a game that has no cheats.
    let onCheats: (() -> Void)?

    @Environment(\.appSettings) private var settings
    @Environment(\.dismiss) private var dismiss

    @State private var confirmsQuit = false

    private var pauseLabel: LocalizedStringResource {
        if let gameTitle { "Pause \(gameTitle)" } else { "Pause game" }
    }

    private var quitLabel: LocalizedStringResource {
        if let gameTitle { "Quit \(gameTitle)" } else { "Quit game" }
    }

    private var quitQuestion: LocalizedStringResource {
        if let gameTitle { "Quit \"\(gameTitle)\"?" } else { "Quit this game?" }
    }

    var body: some View {
        StandardSheet(
            title: confirmsQuit ? quitQuestion : "More",
            surface: .material,
            barAction: confirmsQuit
                ? SheetBarAction("Back", symbol: .back) { showQuitStep(false) }
                : SheetBarAction("Close") { dismiss() }
        ) {
            if confirmsQuit {
                Group {
                    SheetBodyText("Progress you haven't saved will be lost.")
                    SheetDestructiveButton("Quit") {
                        onQuit?()
                        dismiss()
                    }
                }
                .transition(.sheetStep(.later))
            } else {
                // A card fill on the material of the sheet shows as a
                // flat white panel.
                Group {
                    gameRows
                    sessionRows
                }
                .controllerFocusRingInside()
                .clipShape(.rect(cornerRadius: Radius.md))
                .transition(.sheetStep(.first))
            }
        }
    }

    private var gameRows: some View {
        VStack(spacing: 0) {
            InterleavedRows {
                if let onCheats {
                    SheetRow(icon: "wand.and.stars", label: "Show cheats") {
                        onCheats()
                        dismiss()
                    }
                }
                if let multiplier = FastForwardArbiter.usableMultiplier(fastForwardMultiplier) {
                    MenuToggleRow(
                        icon: "hare.fill",
                        label: "Fast forward (\(multiplier)x)",
                        isOn: $fastForwardActive
                    )
                }
                if settings.diagnosticsOverlay {
                    MenuToggleRow(
                        icon: "ladybug.fill",
                        label: "Diagnostics overlay",
                        isOn: $showDebugOverlay
                    )
                }
                if showControllerRemap {
                    SheetRow(icon: "gamecontroller.fill", label: "Controller buttons") {
                        onControllerRemap()
                        dismiss()
                    }
                }
                SheetRow(icon: "square.on.square", label: "Layout profile") {
                    onLayoutProfile()
                    dismiss()
                }
            }
        }
    }

    private var sessionRows: some View {
        VStack(spacing: 0) {
            InterleavedRows {
                SheetRow(icon: "pause.fill", label: pauseLabel) {
                    onPause()
                    dismiss()
                }
                if onQuit != nil {
                    SheetRow(icon: "xmark", label: quitLabel, role: .destructive) { showQuitStep(true) }
                }
            }
        }
    }

    private func showQuitStep(_ shows: Bool) {
        withAnimation(Motion.gentle) { confirmsQuit = shows }
    }
}

/// Puts a separator between the rows that show, and none next to a
/// row that a condition hides.
private struct InterleavedRows<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        if #available(iOS 18.0, *) {
            Group(subviews: content) { rows in
                ForEach(rows) { row in
                    if row.id != rows.first?.id {
                        SheetRowSeparator(leadingColumn: 24)
                    }
                    row
                }
            }
        } else {
            content
        }
    }
}

private struct MenuToggleRow: View {
    let icon: String
    let label: LocalizedStringResource
    @Binding var isOn: Bool

    var body: some View {
        Toggle(isOn: $isOn) {
            HStack(spacing: Spacing.lg) {
                Image(systemName: icon)
                    .foregroundStyle(.primary)
                    .frame(width: 24)
                Text(label)
                    .foregroundStyle(.primary)
            }
        }
        .padding(.horizontal, Spacing.lg)
        .padding(.vertical, Spacing.sm)
    }
}
