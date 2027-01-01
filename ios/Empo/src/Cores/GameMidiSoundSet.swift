// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Mateo M. Additional terms apply: see ADDITIONAL-TERMS.md.

import Foundation
import Observation
import SwiftUI

enum GameMidiSoundSet: String, Codable {
    case builtIn
    /// The file in the game's own `EmpoState/SoundFonts/`.
    case imported
}

/// The MIDI sound set of one game, for the cores that play MIDI music.
/// It shares `game_settings.json` with `GameSettings`.
struct GameMidiSettings: GameSettingsGroup {
    /// nil follows the sound set of the app settings.
    @Setting<GameMidiSoundSet?, RestartFlag> var midiSoundSet: GameMidiSoundSet?

    static func displayLabel(forKey key: String) -> String {
        assert(key == "midiSoundSet")
        return String(localized: "MIDI sound set")
    }

    /// The sound font for the engine. An empty path is the built-in set,
    /// and nil means that neither the player nor the game picked one.
    func soundFont(for container: GameContainer, gameSoundFont: URL?) -> String? {
        if midiSoundSet == .builtIn {
            return ""
        }
        if midiSoundSet == .imported, let file = MidiSoundSet.game(container).current {
            return file.path
        }
        return gameSoundFont?.path ?? MidiSoundSet.app.current?.path
    }
}

struct LaunchedMidiSoundSet {
    private let settings: GameMidiSettings
    private let soundFont: String?
    private let fileNumber: Int?

    init(container: GameContainer, gameSoundFont: URL?) {
        settings = GameMidiSettings.load(from: container.empoStateURL)
        soundFont = settings.soundFont(for: container, gameSoundFont: gameSoundFont)
        fileNumber = Self.fileNumber(of: soundFont)
    }

    /// An import of a file with the same name keeps the path, but the
    /// new file has a different file number.
    private static func fileNumber(of path: String?) -> Int? {
        path.flatMap { (try? FileManager.default.attributesOfItem(atPath: $0))?[.systemFileNumber] as? Int }
    }

    @MainActor func restartRequiredChanges(to current: GameMidiSoundSetState) -> [String] {
        let isSame =
            current.settings == settings && current.soundFont == soundFont
            && Self.fileNumber(of: current.soundFont) == fileNumber
        return isSame ? [] : [GameMidiSettings.displayLabel(forKey: "midiSoundSet")]
    }
}

@MainActor @Observable
final class GameMidiSoundSetState {
    fileprivate(set) var settings: GameMidiSettings
    /// The file in the game's own sound set folder. The picker sets it after an import.
    fileprivate var imported: URL?
    /// The sound font that the game ships. Default plays it, not the app's set.
    var gameSoundFont: URL?

    @ObservationIgnored let container: GameContainer

    init(container: GameContainer, gameSoundFont: URL?) {
        self.container = container
        self.gameSoundFont = gameSoundFont
        settings = GameMidiSettings.load(from: container.empoStateURL)
        imported = MidiSoundSet.game(container).current
    }

    /// Default plays the app's set, which another window can change.
    var soundFont: String? {
        _ = MidiSoundSetCopies.shared.revision(of: .app)
        return settings.soundFont(for: container, gameSoundFont: gameSoundFont)
    }

    var isCopying: Bool { MidiSoundSetCopies.shared.isCopying(into: .game(container)) }

    func reset() {
        try? MidiSoundSet.game(container).removeImported()
        MidiSoundSetCopies.shared.removed(.game(container))
        imported = nil
        settings = GameMidiSettings()
        settings.save(to: container.empoStateURL)
    }
}

struct GameMidiSoundSetSection: View {
    @Bindable var state: GameMidiSoundSetState

    var body: some View {
        Section {
            MidiSoundSetPicker(
                soundSet: .game(state.container),
                defaultSet: defaultSet,
                description: state.gameSoundFont == nil
                    ? Text("Default uses the sound set from Settings.")
                    : Text("Default uses the game's own sound set."),
                choice: choice,
                imported: $state.imported,
                pick: { choice in
                    state.settings.midiSoundSet =
                        switch choice {
                        case .appSetting: nil
                        case .builtIn: .builtIn
                        case .imported: .imported
                        }
                    state.settings.save(to: state.container.empoStateURL)
                }
            )
            // An import can end after the page closed and opened again with a new state.
            .onChange(of: MidiSoundSetCopies.shared.revision(of: .game(state.container))) {
                state.settings = GameMidiSettings.load(from: state.container.empoStateURL)
            }
        } header: {
            Text("Music")
        } footer: {
            Text("How the game's music sounds.")
        }
    }

    private var choice: MidiSoundSetPicker.Choice {
        switch state.settings.midiSoundSet {
        case .builtIn: .builtIn
        case .imported where state.imported != nil: .imported
        case .imported, nil: .appSetting
        }
    }

    private var defaultSet: MidiSoundSetPicker.DefaultSet {
        if let own = state.gameSoundFont {
            return .init(name: own.deletingPathExtension().lastPathComponent, source: .game)
        }
        _ = MidiSoundSetCopies.shared.revision(of: .app)
        if let app = MidiSoundSet.app.current {
            return .init(name: app.deletingPathExtension().lastPathComponent, source: .imported)
        }
        return .init(name: MidiSoundSet.builtInName ?? String(localized: "Built-in"), source: .bundled)
    }
}
