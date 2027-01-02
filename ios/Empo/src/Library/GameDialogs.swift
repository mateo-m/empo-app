// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Mateo M. Additional terms apply: see ADDITIONAL-TERMS.md.

import SwiftUI

/// An import can end while its dialog is open. The dialog still asks what
/// it asked first, so "Stop import" never turns into "Delete" under a press.
struct GameDeletion: Identifiable {
    let game: GameEntry
    let stopsImport: Bool
    var id: String { game.id }

    init(_ game: GameEntry) {
        self.game = game
        stopsImport = game.isImporting
    }
}

struct DeleteGameDialogs: ViewModifier {
    @Binding var deletion: GameDeletion?
    @Binding var saveRescueFailures: [GameEntry]
    let onDelete: (GameEntry) -> Void
    let onDeleteDiscardingSaves: (GameEntry) -> Void

    func body(content: Content) -> some View {
        content
            .empoDialog(item: $deletion) { deletion in
                if deletion.stopsImport {
                    // For an update, the installed game stays, so the text
                    // must not promise to remove files.
                    EmpoDialog(
                        "Stop import?", emblem: "stop.circle",
                        message: Text(
                            "This stops importing \"\(deletion.game.title)\". If you were updating a game you already have, that copy stays as it is."
                        )
                    ) {
                        Button("Keep importing", role: .cancel) {}
                        // An import that ended meanwhile leaves a game that
                        // nobody asked to delete.
                        Button("Stop import", role: .destructive) {
                            if deletion.game.isImporting { onDelete(deletion.game) }
                        }
                    }
                } else {
                    EmpoDialog("Delete this game?", emblem: "trash", message: message(for: deletion.game)) {
                        Button("Cancel", role: .cancel) {}
                        Button("Delete", role: .destructive) { onDelete(deletion.game) }
                    }
                }
            }
            .empoDialog(
                item: Binding(
                    get: { saveRescueFailures.first },
                    set: {
                        // Each dialog that closes takes its game off the
                        // queue, and the next game's dialog opens.
                        if $0 == nil, !saveRescueFailures.isEmpty { saveRescueFailures.removeFirst() }
                    })
            ) { game in
                EmpoDialog(
                    "Couldn't move the saves", emblem: "exclamationmark.triangle",
                    message: Text(
                        "Empo couldn't move the saves for \"\(game.title)\" to Rescued Saves. Free up space and delete again, or delete now and lose those saves. You can't undo this."
                    )
                ) {
                    Button("Keep game", role: .cancel) {}
                    Button("Delete anyway", role: .destructive) { onDeleteDiscardingSaves(game) }
                }
            }
    }

    private func message(for game: GameEntry) -> Text {
        #if os(macOS)
        return Text(
            "This deletes \"\(game.title)\" from this Mac. Empo moves the saves it recognizes to Rescued Saves. Saves it doesn't recognize are deleted with the game. You can't undo this."
        )
        #else
        return Text(
            "This deletes \"\(game.title)\" from your device. Empo moves the saves it recognizes to Rescued Saves. Saves it doesn't recognize are deleted with the game. You can't undo this."
        )
        #endif
    }
}

struct ImportReplaceDialog: ViewModifier {
    @Binding var prompt: ImportReplacePrompt?
    let onReplace: () -> Void

    func body(content: Content) -> some View {
        content.empoDialog(item: $prompt) { prompt in
            EmpoDialog(
                prompt.title, emblem: "arrow.triangle.2.circlepath", message: Text(prompt.message)
            ) {
                Button("Cancel", role: .cancel) {}
                Button("Update", role: .destructive, action: onReplace)
            }
        }
    }
}

struct StopValidationDialog: ViewModifier {
    @Binding var isPresented: Bool
    let onStop: () -> Void

    func body(content: Content) -> some View {
        content.empoDialog(isPresented: $isPresented) {
            EmpoDialog(
                "Stop import?", emblem: "stop.circle",
                message: Text("Empo is still checking this game. If you stop now, Empo won't import it.")
            ) {
                Button("Keep importing", role: .cancel) {}
                Button("Stop import", role: .destructive, action: onStop)
            }
        }
    }
}

struct InvalidGameDialog: ViewModifier {
    @Binding var reason: String?

    func body(content: Content) -> some View {
        content.empoDialog(
            isPresented: Binding(get: { reason != nil }, set: { if !$0 { reason = nil } })
        ) {
            EmpoDialog(
                "This game won't open", emblem: "exclamationmark.triangle", message: reason.map(Text.init)
            ) {
                Button("Got it") {}
            }
        }
    }
}

/// A launch the game's core warned about. The user can play anyway.
struct WarnedLaunch: Identifiable {
    let game: GameEntry
    let warning: LaunchWarning

    var id: String { game.id }
}

struct LaunchWarningDialog: ViewModifier {
    @Binding var launch: WarnedLaunch?
    let onContinue: (GameEntry) -> Void
    @State private var showsRTPFiles = false

    func body(content: Content) -> some View {
        content
            .empoSheet(isPresented: $showsRTPFiles) { RTPFilesSheet() }
            .empoDialog(item: $launch) { launch in
                EmpoDialog(
                    launch.warning.title, emblem: "puzzlepiece.extension",
                    message: Text(launch.warning.message)
                ) {
                    Button("Cancel", role: .cancel) {}
                    if launch.warning.offersRTPFiles {
                        Button(launch.warning.confirm) { onContinue(launch.game) }
                            .secondDialogAnswer()
                        Button("Add files") { showsRTPFiles = true }
                    } else {
                        Button(launch.warning.confirm) { onContinue(launch.game) }
                    }
                }
            }
    }
}

struct DeleteFailure: Identifiable {
    let id = UUID()
    let title: String
    let message: String
}

struct LibraryFailureDialogs: ViewModifier {
    @Binding var importAlert: ImportPipelineAlert?
    @Binding var deleteFailure: DeleteFailure?

    func body(content: Content) -> some View {
        content
            .empoDialog(item: $importAlert) { alert in
                EmpoDialog(alert.title, emblem: "exclamationmark.triangle", message: Text(alert.message)) {
                    Button("Got it") {}
                }
            }
            .empoDialog(item: $deleteFailure) { failure in
                EmpoDialog(
                    failure.title, emblem: "exclamationmark.triangle", message: Text(failure.message)
                ) {
                    Button("Got it") {}
                }
            }
    }
}
