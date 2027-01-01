// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Mateo M. Additional terms apply: see ADDITIONAL-TERMS.md.

import Foundation
import GameProbe
import SwiftUI

/// One Ren'Py core for each Python, because a game with Python 2 code
/// stops with an error in Python 3. Ren'Py 7 is the last one with
/// Python 2, and also runs the games of the versions before it.
struct RenpyCore: GameCore {
    let version: String
    let gamesLine: String
    let madeWith = "Ren'Py"

    var framework: String { "Renpy\(version)Core" }
    var displayName: String {
        String(
            localized: "Ren'Py \(version) core",
            comment: "Game cores screen. The placeholder is the version of Ren'Py, 7 or 8.")
    }

    static let all = [
        RenpyCore(version: "7", gamesLine: String(localized: "Runs games made with Ren'Py 7 or older")),
        RenpyCore(version: "8", gamesLine: String(localized: "Runs games made with Ren'Py 8")),
    ]

    // Ren'Py skips the text that the person has read while Ctrl is down,
    // and has nothing on Z and B (renpy/common/00keymap.rpy).
    func defaultKeys(forGameAt root: URL) -> [GameKey] {
        [
            GameKey(label: "Enter", scancode: Int32(GAMECORE_SCANCODE_RETURN)),
            GameKey(label: "Escape", scancode: Int32(GAMECORE_SCANCODE_ESCAPE)),
            GameKey(label: "Ctrl", scancode: Int32(GAMECORE_SCANCODE_LCTRL)),
            GameKey(label: "H", scancode: Int32(GAMECORE_SCANCODE_H)),
        ]
    }

    func isGameRoot(_ url: URL, fileManager: FileManager) -> Bool {
        RenpyGame.isGameRoot(url, fileManager: fileManager)
            && RenpyGame.usesPython2(url, fileManager: fileManager) == (version == "7")
    }

    /// One file of `renpy/` and one of `game/` show that a folder is a
    /// game. Older releases have only an `.rpa` archive in `game/`. The
    /// name of a `.py` or `.sh` file beside `game/` is the title of a
    /// compiled game, and the path alone does not tell which files those
    /// are.
    func archiveEntryUse(_ entry: ArchiveEntry) -> ArchiveEntryUse {
        if entry.isIn("game"), ["script_version.txt", "options.rpy"].contains(entry.lowercaseName) {
            return .extract
        }
        if entry.isIn("game", "gui"), ["main_menu.png", "window_icon.png"].contains(entry.lowercaseName) {
            return .extract
        }
        let suffix = (entry.lowercaseName as NSString).pathExtension
        if entry.isUnder("game"), ["rpa", "rpyc", "rpy"].contains(suffix) { return .makeEmptyFile }
        if entry.isIn("renpy"), ["__init__.pyo", "__init__.pyc"].contains(entry.lowercaseName) {
            return .makeEmptyFile
        }
        return ["py", "sh"].contains(suffix) ? .makeEmptyFile : .skip
    }

    /// Ren'Py for a computer keeps a copy of the saves in `game/saves`.
    /// The core saves in `saves`, which Empo backs up, and keeps when it
    /// updates or deletes the game. A game that was copied out of Empo and
    /// then played on a computer has both.
    func prepareImport(of root: URL) throws {
        let fm = FileManager.default
        let copied = root.appendingPathComponent("game/saves")
        guard fm.fileExists(atPath: copied.path) else { return }
        try GameTreeUpdate.normalizeOwnerWritable(at: root)
        try GameTreeUpdate.mergeSaves(from: copied, into: root.appendingPathComponent("saves"))
    }

    /// Ren'Py signs each save with a private key, and asks the person
    /// about a save that another key signed. The app and the game process
    /// have the app group in common, so there they use one key. It is not
    /// with the games, because the Files app shows that folder.
    func launch(_ container: GameContainer) -> [CoreSetting] {
        let library =
            DataDirectory.appGroupURL?.appendingPathComponent("Library") ?? URL.libraryDirectory
        let folder = library.appendingPathComponent("Application Support/RenPy")
        return [CoreSetting(GAMECORE_SETTING_SIGNING_KEY_FOLDER, folder.path)]
    }

    func title(at root: URL) -> String? {
        RenpyGame.title(at: root)
    }

    func titlePicture(at root: URL) -> URL? {
        RenpyGame.titlePicture(at: root)
    }

    /// The game has its own settings for the picture, the sound and the
    /// speed of the text, and reads touches itself.
    @MainActor func settingsPage(_ model: GameSettingsModel) -> AnyView {
        #if os(iOS)
        AnyView(LayoutSettingsSection(model: model))
        #else
        AnyView(EmptyView())
        #endif
    }
}
