// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Mateo M. Additional terms apply: see ADDITIONAL-TERMS.md.

import Foundation
import GameProbe

/// What Empo tells Empo Player about the game to run. Empo passes it
/// as JSON after `--launch`.
struct PlayerLaunch: Codable {
    let title: String
    let corePath: String
    let gamePath: String
    let userDataDirectory: String?
    let fontsDirectory: String
    let verticalAlignment: GameCoreVerticalAlignment
    let fixedAspectRatio: Bool
    let settings: [CoreSetting]
    let debugLogPath: String?
    let caBundlePath: String?
    let iconPath: String?
    let supportsCheats: Bool
    let live: PlayerLiveSettings

    static let argument = "--launch"
    /// Empo Player opens the core at the path after it, then ends with
    /// status 0, or 70 when the core does not open.
    static let checkCoreArgument = "--check-core"

    func arguments() throws -> [String] {
        // JSONEncoder always writes UTF-8, so the decode cannot fail.
        // swiftlint:disable:next optional_data_string_conversion
        [Self.argument, String(decoding: try JSONEncoder().encode(self), as: UTF8.self)]
    }

    /// Nil when the process has no `--launch` argument.
    static func fromProcessArguments() throws -> PlayerLaunch? {
        let arguments = ProcessInfo.processInfo.arguments
        guard let index = arguments.firstIndex(of: argument), index + 1 < arguments.count else { return nil }
        return try JSONDecoder().decode(PlayerLaunch.self, from: Data(arguments[index + 1].utf8))
    }
}

/// The settings that a running game takes without a restart. When one
/// changes, Empo writes all of them to the standard input of Empo
/// Player as one JSON line.
struct PlayerLiveSettings: Codable {
    /// Oldest first.
    let bindingLayers: [BindingMap]
    let fastForwardMultiplier: Int?
    /// The SDL mapping lines from Settings > Controller.
    let controllerMappings: [String]
}

extension GameCoreVerticalAlignment: @retroactive Codable {}

/// A JSON line that Empo Player writes to its standard output for Empo.
enum PlayerMessage: Codable {
    case paused
    case resumed
    /// Nil when the game stopped without a message.
    case error(String?)
    case info(String)
    case saveLoaded
    /// The engine repaired a save. The detail is "<file name>: <fault>".
    case saveRepaired(String)
    /// The name is "<library>:<function>".
    case windowsFunctionMissing(String)
    case gameRestarted(atTitle: Bool, stop: String)
}
