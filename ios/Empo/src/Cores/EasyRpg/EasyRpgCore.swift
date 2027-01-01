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
        let midiSoundFont = GameMidiSettings.load(from: container.empoStateURL).soundFont(
            for: container, gameSoundFont: EasyRpgGame.soundFont(at: container.gameURL))
        let isBuiltIn = midiSoundFont?.isEmpty ?? true
        // The RTP of the game's own version comes first. A file that it
        // lacks can be in the other one.
        let needed = rtp(of: container)
        let rtpFolders = [needed, needed == .rpg2003 ? .rpg2000 : .rpg2003]
            .filter(RTPLibrary.isInstalled).map { RTPLibrary.folderURL($0).path }
        return [
            smoothScaling(GameSettings.load(from: container.empoStateURL)),
            CoreSetting(
                GAMECORE_SETTING_MIDI_SOUND_FONT,
                (isBuiltIn ? MidiSoundSet.builtIn?.path : midiSoundFont) ?? ""),
            CoreSetting(GAMECORE_SETTING_RTP_FOLDERS, rtpFolders.joined(separator: ":")),
        ]
    }

    func launchWarning(for container: GameContainer, gameTitle: String) -> LaunchWarning? {
        guard let missing = EasyRpgGame.missingRTP(at: container.gameURL),
            !RTPLibrary.isInstalled(missing)
        else { return nil }
        return LaunchWarning(
            title: String(localized: "This game needs extra RPG Maker files"),
            message: String(
                localized: """
                    "\(gameTitle)" uses shared \(missing.engineName) files that don't come with it. \
                    Without them, some pictures and sounds may be different or missing.
                    """,
                comment:
                    "The first placeholder is the game title. The second is an RPG Maker version, such as RPG Maker 2000."
            ),
            confirm: String(localized: "Play anyway"),
            offersRTPFiles: true)
    }

    private func rtp(of container: GameContainer) -> RTPPackage {
        EasyRpgGame.is2003(at: container.gameURL) ? .rpg2003 : .rpg2000
    }

    @MainActor func makeSettings(for container: GameContainer) -> (any CoreSettings)? {
        EasyRpgSettingsState(container: container)
    }

    @MainActor func launchedSettings(for container: GameContainer) -> (any CoreLaunchedSettings)? {
        EasyRpgLaunchedSettings(container: container)
    }

    @MainActor func settingsPage(_ model: GameSettingsModel) -> AnyView {
        AnyView(
            Group {
                GameplaySettingsSection(model: model)
                DisplaySettingsSection(model: model, fields: [.smoothScaling])
                #if os(iOS)
                LayoutSettingsSection(model: model)
                #endif
                if let state = model.coreSettings as? EasyRpgSettingsState {
                    GameMidiSoundSetSection(state: state.midi)
                }
                #if os(iOS)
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

private struct EasyRpgLaunchedSettings: CoreLaunchedSettings {
    let midi: LaunchedMidiSoundSet

    init(container: GameContainer) {
        midi = LaunchedMidiSoundSet(
            container: container, gameSoundFont: EasyRpgGame.soundFont(at: container.gameURL))
    }

    func restartRequiredChanges(to current: any CoreSettings) -> [String] {
        guard let current = current as? EasyRpgSettingsState else { return [] }
        return midi.restartRequiredChanges(to: current.midi)
    }
}

@MainActor
private final class EasyRpgSettingsState: CoreSettings {
    let midi: GameMidiSoundSetState

    init(container: GameContainer) {
        midi = GameMidiSoundSetState(
            container: container, gameSoundFont: EasyRpgGame.soundFont(at: container.gameURL))
    }

    var hasCustomizations: Bool { midi.settings.hasCustomizations }
    var isBusy: Bool { midi.isCopying }
    /// The picker saves each choice itself.
    func save() {}
    func reset() { midi.reset() }
}
