// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Mateo M. Additional terms apply: see ADDITIONAL-TERMS.md.

import SwiftUI

struct DeleteGameDialogs: ViewModifier {
    @Binding var game: GameEntry?
    @Binding var saveRescueFailures: [GameEntry]
    let onDelete: (GameEntry) -> Void
    let onDeleteDiscardingSaves: (GameEntry) -> Void

    func body(content: Content) -> some View {
        content
            .empoDialog(item: $game) { game in
                EmpoDialog("Delete this game?", emblem: "trash", message: message(for: game)) {
                    Button("Cancel", role: .cancel) {}
                    #if os(macOS)
                    Button("Delete") { onDelete(game) }
                    #else
                    Button("Delete", role: .destructive) { onDelete(game) }
                    #endif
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
                    #if os(macOS)
                    Button("Keep Game", role: .cancel) {}
                    Button("Delete Anyway", role: .destructive) { onDeleteDiscardingSaves(game) }
                    #else
                    Button("Keep game", role: .cancel) {}
                    Button("Delete anyway", role: .destructive) { onDeleteDiscardingSaves(game) }
                    #endif
                }
            }
    }

    private func message(for game: GameEntry) -> Text {
        if game.isImporting {
            // For an update, the installed game stays, so the text must
            // not promise to remove files.
            return Text(
                "This stops importing \"\(game.title)\". If you were updating a game you already have, that copy stays as it is."
            )
        }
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
            let message = Text("Empo is still checking this game. If you stop now, Empo won't import it.")
            #if os(macOS)
            return EmpoDialog("Stop Import?", emblem: "stop.circle", message: message) {
                Button("Keep Importing", role: .cancel) {}
                Button("Stop Import", action: onStop)
            }
            #else
            return EmpoDialog("Stop import?", emblem: "stop.circle", message: message) {
                Button("Keep importing", role: .cancel) {}
                Button("Stop import", role: .destructive, action: onStop)
            }
            #endif
        }
    }
}

struct InvalidGameDialog: ViewModifier {
    @Binding var reason: String?

    func body(content: Content) -> some View {
        content.empoDialog(
            isPresented: Binding(get: { reason != nil }, set: { if !$0 { reason = nil } })
        ) {
            #if os(macOS)
            EmpoDialog(
                "This game won't open.", emblem: "exclamationmark.triangle", message: reason.map(Text.init)
            ) {
                Button("OK") {}
            }
            #else
            EmpoDialog(
                "This game won't open", emblem: "exclamationmark.triangle", message: reason.map(Text.init)
            ) {
                Button("Got it") {}
            }
            #endif
        }
    }
}
