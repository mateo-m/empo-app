// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Mateo M. Additional terms apply: see ADDITIONAL-TERMS.md.

import SwiftUI

struct GameContextMenuModifier: ViewModifier {
    let game: GameEntry
    var appState: AppState
    let onPlay: () -> Void
    /// Stop an in-flight import. When set and the game is
    /// `.importing`, the menu shows only this action (matching the
    /// stop control on the card/row).
    let onCancelImport: (() -> Void)?
    /// Optional "Select multiple" action that pre-seeds selection mode with
    /// this game. nil hides the row (e.g. while the library is
    /// already in selection mode, where the entry would be a no-op).
    let onSelect: (() -> Void)?
    @Binding var gameToDelete: GameEntry?
    @Binding var gameForSettings: GameEntry?
    @Binding var gameForInfo: GameEntry?
    @Environment(\.pauseManager) private var pauseManager

    private var isPaused: Bool { pauseManager.pausedGame?.id == game.id }

    func body(content: Content) -> some View {
        content.contextMenu {
            if game.isImporting, let onCancelImport {
                Button(role: .destructive, action: onCancelImport) {
                    Label("Stop import", systemImage: "xmark.circle")
                }
            } else {
                if case .ready = game.status {
                    Button {
                        onPlay()
                    } label: {
                        Label(isPaused ? "Resume" : "Play", systemImage: "play.fill")
                    }

                    Divider()

                    Button {
                        gameForInfo = game
                    } label: {
                        Label("Info", systemImage: "info.circle")
                    }

                    Button {
                        gameForSettings = game
                    } label: {
                        Label("Settings", systemImage: "gearshape")
                    }
                }

                if let onSelect, !GameLibrary.isInUse(game) {
                    Divider()
                    Button(action: onSelect) {
                        Label("Select multiple", systemImage: "checklist")
                    }
                }

                if !GameLibrary.isInUse(game) {
                    Divider()

                    Button(role: .destructive) {
                        gameToDelete = game
                    } label: {
                        Label("Delete", systemImage: "trash")
                    }
                }
            }
        }
        .tint(nil)
        // A controller can't open a context menu, so Y opens the game's
        // settings until the menu actions get a controller list of their own.
        .controllerFocusMore(game.status == .ready ? { gameForSettings = game } : nil)
    }
}

extension View {
    func gameContextMenu(
        game: GameEntry,
        appState: AppState,
        onPlay: @escaping () -> Void,
        onCancelImport: (() -> Void)? = nil,
        onSelect: (() -> Void)? = nil,
        gameToDelete: Binding<GameEntry?>,
        gameForSettings: Binding<GameEntry?>,
        gameForInfo: Binding<GameEntry?>
    ) -> some View {
        modifier(
            GameContextMenuModifier(
                game: game,
                appState: appState,
                onPlay: onPlay,
                onCancelImport: onCancelImport,
                onSelect: onSelect,
                gameToDelete: gameToDelete,
                gameForSettings: gameForSettings,
                gameForInfo: gameForInfo
            ))
    }
}
