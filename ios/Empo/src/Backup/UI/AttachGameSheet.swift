import GameProbe
import SwiftUI

/// The attach of SPEC 11.11: the user names the game a snapshot
/// restores into.
///
/// The alias lands in the chosen game's `EmpoState/`, so the next
/// snapshot of that game matches on its own and this sheet never
/// opens again for it.
struct AttachGameSheet: View {

    let snapshot: SnapshotIdentity
    let attached: (GameContainer) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var chosen: GameContainer?
    @State private var failedGame: GameContainer?

    private let games: [GameContainer]
    private let names: [String: String]

    init(snapshot: SnapshotIdentity, attached: @escaping (GameContainer) -> Void) {
        self.snapshot = snapshot
        self.attached = attached
        games = GameContainer.discover().sorted { $0.folderName < $1.folderName }
        names = Dictionary(
            uniqueKeysWithValues: games.map { ($0.folderName, BackupGameNames.name(of: $0)) })
    }

    var body: some View {
        StandardSheet(
            title: chosen.map { AttachAction.confirmTitle(targetGameName: name(of: $0)) }
                ?? AttachAction.pickTitle,
            barAction: chosen == nil
                ? SheetBarAction(AttachAction.cancelLabel) { dismiss() }
                : SheetBarAction("Back", symbol: .back) { show(nil) }
        ) {
            if let chosen {
                Group {
                    SheetBodyText(AttachAction.confirmBody(targetGameName: name(of: chosen)))
                    SheetPrimaryButton(AttachAction.confirmLabel(targetGameName: name(of: chosen))) {
                        attach(to: chosen)
                    }
                }
                .transition(.sheetStep(.later))
            } else {
                Group {
                    SheetBodyText(
                        AttachAction.pickBody(snapshotName: snapshot.containerFolderName))
                    gameCard
                }
                .transition(.sheetStep(.first))
            }
        }
        .empoDialog(
            isPresented: Binding(
                get: { failedGame != nil }, set: { if !$0 { failedGame = nil } })
        ) {
            EmpoDialog(
                AttachAction.failedTitle(targetGameName: failedGame.map(name) ?? ""),
                emblem: "exclamationmark.triangle", message: Text(AttachAction.failedBody)
            ) {
                Button(AttachAction.failedDismissLabel) {}
            }
        }
    }

    private var gameCard: some View {
        SheetCard {
            ForEach(Array(games.enumerated()), id: \.element) { index, game in
                if index > 0 {
                    SheetRowSeparator()
                }
                Button {
                    show(game)
                } label: {
                    HStack(spacing: Spacing.md) {
                        BackupGameArtwork(
                            gameKey: BackupKeys.gameKey(containerFolderName: game.folderName))
                        Text(name(of: game))
                            .foregroundStyle(.primary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(Spacing.lg)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.empoPlain)
            }
        }
    }

    private func show(_ game: GameContainer?) {
        withAnimation(Motion.gentle) { chosen = game }
    }

    private func name(of game: GameContainer) -> String {
        names[game.folderName] ?? game.folderName
    }

    private func attach(to game: GameContainer) {
        // The restore finds its game through the alias, so a restore
        // with no saved alias would have no game to go into.
        do {
            try GameIdentities.attach(snapshot, to: game)
        } catch {
            failedGame = game
            return
        }
        dismiss()
        attached(game)
    }
}
