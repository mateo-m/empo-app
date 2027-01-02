// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Mateo M. Additional terms apply: see ADDITIONAL-TERMS.md.

import GameProbe
import SwiftUI

/// Presents the one-time sheet after the pre-literal save heal
/// restored renamed save files (an engine defect in v0.5.0-v0.6.0
/// renamed saves to "*.pre-literal.bak" chains on devices. See
/// `PreLiteralSaveHeal`). Self-contained on purpose: it loads the
/// pending ledger, matches artwork against the loaded library
/// entries, and clears the ledger on any dismissal - the library
/// view only attaches the modifier.
struct SaveRecoveryPresentation: ViewModifier {
    /// Loaded library entries, for artwork matching.
    let games: [GameEntry]
    let prompts: LaunchPrompts
    /// False while the splash is still up. One-time surfaces wait
    /// for the splash: a sheet sliding over the splash animation
    /// is noise, and the user must see the library the sheet
    /// talks about.
    var active: Bool = true

    @State private var records: [SaveRecoveryLedger.Record] = []

    /// Presentation derives from the pending records, and any
    /// dismissal (Done or a swipe) acknowledges them - the sheet
    /// is one-time, like the duplicate-games notice.
    private var isPresented: Binding<Bool> {
        Binding(
            get: { active && prompts.showing == .saveRecovery && !records.isEmpty },
            set: { presented in
                if !presented {
                    DataDirectory.clearSaveRecoveries(shown: records)
                    records = []
                }
            }
        )
    }

    /// Artwork per recovered name. The data-directory name is the
    /// INI title for almost every game, and since v0.5 the
    /// container folder name (the entry id) IS the INI title - so
    /// the id match covers the common case and the display-title
    /// match covers custom titles. No match falls back to the
    /// placeholder mark.
    private var artworkPaths: [String: String] {
        var paths: [String: String] = [:]
        for record in records {
            let entry =
                games.first { $0.id == record.name }
                ?? games.first { $0.title == record.name }
            if let path = entry?.artworkPath {
                paths[record.name] = path
            }
        }
        return paths
    }

    func body(content: Content) -> some View {
        content
            .task {
                records = DataDirectory.pendingSaveRecoveries()
                if !records.isEmpty { prompts.wait(.saveRecovery) }
            }
            .empoSheet(
                isPresented: isPresented,
                onDismiss: { prompts.done(.saveRecovery) },
                content: {
                    SaveRecoverySheet(
                        isPresented: isPresented,
                        records: records,
                        artworkPaths: artworkPaths
                    )
                }
            )
    }
}

/// The sheet itself, in the activity-summary shape the system
/// uses for post-update work: a leading symbol and short
/// explanation, one row per recovered game with its artwork and
/// restored files, a per-row "Files" action that jumps straight
/// to the game's data folder, and a footer that says the renamed
/// backup copies still exist - so a user who wanted a different
/// save can restore one by hand.
private struct SaveRecoverySheet: View {
    @Binding var isPresented: Bool
    let records: [SaveRecoveryLedger.Record]
    let artworkPaths: [String: String]

    private static let emblem =
        if #available(iOS 18.0, macOS 15.0, *) {
            "checkmark.arrow.trianglehead.counterclockwise"
        } else {
            "checkmark.gobackward"
        }

    var body: some View {
        StandardSheet(
            title: "Saves recovered",
            emblem: Self.emblem
        ) {
            SheetBodyText(
                LocalizedStringResource(
                    "A bug in earlier versions of Empo renamed save files on this device, so games showed only \"New Game\". Empo restored the most recent save for each game below.",
                    comment: "\"New Game\" is the menu item a game shows when it finds no save."
                )
            )

            SheetCard {
                let sorted = records.sorted {
                    $0.name.localizedStandardCompare($1.name) == .orderedAscending
                }
                ForEach(sorted) { record in
                    if record.id != sorted.first?.id {
                        SheetRowSeparator()
                    }
                    SaveRecoveryRow(
                        record: record,
                        artworkPath: artworkPaths[record.name]
                    )
                }
            }

            SheetFootnote(
                "Empo kept the renamed copies as backups. If a restored save isn't the one you wanted, tap Files on that game to find them."
            )
        } footer: {
            SheetPrimaryButton("Done") { isPresented = false }
        }
        // This sheet announces a rare, good outcome (recovered
        // saves), so it earns a one-time success haptic. Everyday
        // sheets stay silent on presentation.
        .onAppear { Haptics.success() }
    }
}

/// One recovered game: artwork, name, restored files, and the
/// Files-app deep link into the healed directory
/// (`record.directory` - a data directory, org-nested or not,
/// or a container's `UserData/` on the fallback path). The WHOLE
/// row is the tap target - a small trailing pill alone would sit
/// under the 44pt minimum - and the trailing affordance is
/// decoration, not a nested button.
private struct SaveRecoveryRow: View {
    let record: SaveRecoveryLedger.Record
    let artworkPath: String?

    var body: some View {
        Button {
            Haptics.tap()
            openInFiles()
        } label: {
            HStack(spacing: Spacing.lg) {
                GameArtworkView(
                    artworkPath: artworkPath,
                    placeholderIconSize: 20,
                    size: 44,
                    cornerRadius: Radius.sm
                )

                VStack(alignment: .leading, spacing: 2) {
                    Text(record.name)
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                    Text(subtitle)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                }

                Spacer(minLength: Spacing.md)

                HStack(spacing: Spacing.xs) {
                    Text(
                        "Files",
                        comment: "The name of Apple's Files app. Use the name the app has in this language.")
                    Image(systemName: "arrow.up.forward")
                        .font(.caption.weight(.semibold))
                }
                .font(.subheadline.weight(.medium))
                .foregroundStyle(Color.brand)
            }
            .padding(.horizontal, Spacing.lg)
            .padding(.vertical, Spacing.md)
            .contentShape(Rectangle())
        }
        .buttonStyle(.empoPlain)
        .accessibilityLabel(
            LocalizedStringResource(
                "\(record.name), restored \(subtitle)",
                comment: "First placeholder: the game's name. Second: a list of save file names.")
        )
        .accessibilityHint("Opens this game's folder in Files")
    }

    private var subtitle: String {
        record.files.sorted { $0.localizedStandardCompare($1) == .orderedAscending }
            .formatted(.list(type: .and, width: .narrow))
    }

    private func openInFiles() {
        // The ledger's Documents-relative directory is the one
        // true location: data directories nest under org folders,
        // and fallback heals live inside the game container.
        let path = DataDirectory.documentsRootURL
            .appendingPathComponent(record.directory, isDirectory: true).path
        if let url = DataDirectory.filesAppURL(for: path) {
            UIApplication.shared.open(url)
        }
    }
}
