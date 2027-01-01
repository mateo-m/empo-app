// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Mateo M. Additional terms apply: see ADDITIONAL-TERMS.md.

import GameProbe
import SwiftUI

struct PlayerDialog: Identifiable {
    enum Kind: Equatable {
        /// Nil when the game stopped without a message.
        case error(String?)
        case info(String)
        case quit
    }

    let id = UUID()
    let kind: Kind
}

/// What shows over the game.
@MainActor
@Observable
final class PlayerDialogs {
    enum PauseReason { case user, minimized, hidden }

    /// Each dialog waits for the answer to the one before it.
    var queue: [PlayerDialog] = [] { didSet { coverChanged(coversGame) } }
    var showsMenu = false { didSet { coverChanged(coversGame) } }
    var pauseReasons: Set<PauseReason> = []
    /// A press in the same moment must not reach the game, so this does
    /// not wait for SwiftUI.
    @ObservationIgnored var coverChanged: (Bool) -> Void = { _ in }

    /// The controller then drives the sheet over the game, and not the game.
    var coversGame: Bool { showsMenu || !queue.isEmpty }

    var hasError: Bool {
        queue.contains { if case .error = $0.kind { true } else { false } }
    }
}

/// An empty view in the game window. The dialogs and the More menu are
/// sheets of it.
struct PlayerDialogsHost: View {
    let player: PlayerAppDelegate
    let gameTitle: String
    @Bindable var dialogs: PlayerDialogs

    var body: some View {
        Color.clear
            .empoDialog(
                item: Binding(
                    get: { dialogs.queue.first },
                    set: { if $0 == nil { player.dialogClosed() } }),
                content: dialog
            )
            .controllerMenuSheet(String(localized: "More"), isPresented: $dialogs.showsMenu) {
                PlayerMenuItems(player: player, gameTitle: gameTitle)
            }
    }

    private func dialog(_ dialog: PlayerDialog) -> EmpoDialog<some View> {
        EmpoDialog(title(of: dialog.kind), emblem: emblem(of: dialog.kind), message: message(of: dialog.kind))
        {
            switch dialog.kind {
            case .error: Button("Got it") {}
            case .info: Button("Continue") {}
            case .quit:
                Button("Cancel", role: .cancel) {}
                Button("Quit", role: .destructive) { player.quitConfirmed() }
            }
        }
    }

    private func title(of kind: PlayerDialog.Kind) -> String {
        switch kind {
        case .error: String(localized: "The game stopped")
        case .info: gameTitle
        case .quit: String(localized: "Quit \"\(gameTitle)\"?")
        }
    }

    private func emblem(of kind: PlayerDialog.Kind) -> String {
        switch kind {
        case .error: "exclamationmark.triangle"
        case .info: "info.circle"
        case .quit: "power"
        }
    }

    private func message(of kind: PlayerDialog.Kind) -> Text {
        switch kind {
        case .error(let message?), .info(let message): Text(verbatim: message)
        case .error(nil): Text("Something went wrong while it was running.")
        case .quit: Text("Progress you haven't saved will be lost.")
        }
    }
}

/// The commands of the menu bar that a player needs, because a controller
/// cannot reach the menu bar.
private struct PlayerMenuItems: View {
    let player: PlayerAppDelegate
    let gameTitle: String

    var body: some View {
        if !player.isPaused {
            if player.actions.isAvailable(EmpoActionCatalog.toggleCheats) {
                Button("Show cheats") { player.showCheats(nil) }
            }
            if let multiplier = player.actions.runtime.fastForwardMultiplier {
                ControllerMenuOption(isSelected: player.actions.runtime.fastForwardActive) {
                    player.toggleFastForward(nil)
                } label: {
                    Text("Fast forward (\(multiplier)x)")
                }
            }
        }
        Button(player.isPaused ? "Resume" : "Pause") { player.togglePause(nil) }
        Button(player.isFullScreen ? "Exit full screen" : "Enter full screen") { player.toggleFullScreen() }
        Button("Quit \(gameTitle)", role: .destructive) { player.closeGame(nil) }
    }
}
