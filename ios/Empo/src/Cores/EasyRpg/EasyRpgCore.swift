// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Mateo M. Additional terms apply: see ADDITIONAL-TERMS.md.

import Foundation
import GameProbe
import SwiftUI

struct EasyRpgCore: GameCore {
    let framework = "EasyRpgCore"
    var displayName: String { String(localized: "RPG Maker 2000 and 2003 core") }
    var gamesLine: String { String(localized: "Runs RPG Maker 2000 and 2003 games") }
    let madeWith = "RPG Maker"

    /// The core waits for its game thread to stop, and the Player frees
    /// the game before the thread ends.
    var canKillSession: Bool { true }

    // EasyRPG Player reads B as cancel, like Escape, and Shift as a key
    // of its own (GetDefaultButtonMappings in input_buttons_desktop.cpp).
    func defaultKeys(forGameAt root: URL) -> [GameKey] { GameKey.standardWithShift }

    func isGameRoot(_ url: URL, fileManager: FileManager) -> Bool {
        EasyRpgGame.isGameRoot(url, fileManager: fileManager)
    }

    func archiveEntryUse(_ entry: ArchiveEntry) -> ArchiveEntryUse {
        if ["rpg_rt.ldb", "rpg_rt.lmt", "rpg_rt.ini"].contains(entry.lowercaseName) { return .extract }
        let isPicture = [".bmp", ".png"].contains(where: entry.lowercaseName.hasSuffix)
        return entry.isIn("title") && isPicture ? .extract : .skip
    }

    func title(at root: URL) -> String? {
        EasyRpgGame.title(at: root)
    }

    /// The INI file of a game can be missing or without a title.
    var usesFolderName: Bool { true }

    func titlePicture(at root: URL) -> URL? {
        EasyRpgGame.titlePicture(at: root)
    }

    func madeWith(at root: URL) -> String {
        EasyRpgGame.is2003(at: root) ? "RPG Maker 2003" : "RPG Maker 2000"
    }

    func launch(_ container: GameContainer) -> [CoreSetting] {
        [smoothScaling(GameSettings.load(from: container.empoStateURL))]
    }

    @MainActor func settingsPage(_ model: GameSettingsModel) -> AnyView {
        AnyView(
            Group {
                GameplaySettingsSection(model: model)
                DisplaySettingsSection(model: model, fields: [.smoothScaling])
                #if os(iOS)
                LayoutSettingsSection(model: model)
                Section {
                    TouchMouseToggle(model: model)
                } header: {
                    Text("Controls")
                } footer: {
                    Text("This works only in games that use a mouse.")
                }
                #endif
            })
    }
}
