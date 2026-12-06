// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Mateo M. Additional terms apply: see ADDITIONAL-TERMS.md.

import Foundation
import GameProbe
import SwiftUI

struct MkxpCore: GameCore {
    let framework = "MkxpCore"
    let madeWith = "RPG Maker"
    let waitsForAlerts = true
    let reportsSaveLoads = true

    /// Import refuses a game the mask does not cover, so the name and the
    /// line follow the mask. cores/mkxp/check-framework.sh allows 3, which is
    /// RGSS1 and RGSS2, and 7, which adds RGSS3. A build without the core
    /// has 0, and its refusal names the full core.
    var displayName: String {
        rgssVersionMask == 3
            ? String(localized: "RPG Maker XP and VX core")
            : String(localized: "RPG Maker XP, VX and VX Ace core")
    }

    var gamesName: String {
        rgssVersionMask == 7 ? "RPG Maker XP, VX and VX Ace" : "RPG Maker XP and VX"
    }

    var gamesLine: String {
        rgssVersionMask == 7
            ? String(localized: "Runs RPG Maker XP, VX and VX Ace games")
            : String(localized: "Runs RPG Maker XP and VX games")
    }

    /// The core loads a cheat menu script, which opens on HOME while the
    /// bridge flag is on.
    var supportsCheats: Bool { true }

    /// Which RGSS versions the core runs, as the bitmask that
    /// cores/mkxp/build-framework-ios.sh writes. It depends on the
    /// Ruby versions the core carries: Ruby 1.8 alone runs RGSS1 and
    /// RGSS2, and Ruby 3 with the syntax rewrite runs all three. Zero
    /// when this build has no RPG Maker core.
    var rgssVersionMask: Int {
        bundle?.object(forInfoDictionaryKey: "EmpoCoreRGSSVersionMask") as? Int ?? 0
    }

    // MARK: - Import

    func isGameRoot(_ url: URL, fileManager: FileManager) -> Bool {
        guard let items = try? fileManager.contentsOfDirectory(atPath: url.path) else { return false }
        if items.contains(where: { Self.rgssVersion(fromArchive: $0) != nil }) { return true }
        if items.contains(where: { $0.lowercased() == "mkxp.json" }), Self.customScriptPath(url) != nil {
            return true
        }
        return items.contains {
            $0.lowercased().hasSuffix(".ini") && Self.iniScripts(url.appendingPathComponent($0)) != nil
        }
    }

    /// An RGSS archive holds the whole game, so the probe marks its folder
    /// instead of extracting it.
    func archiveEntryUse(_ entry: ArchiveEntry) -> ArchiveEntryUse {
        let name = entry.lowercaseName
        if Self.rgssVersion(fromArchive: name) != nil { return .markRoot }
        if name.hasSuffix(".ini") || name == "mkxp.json" { return .extract }
        if entry.isIn("data"), name.hasPrefix("scripts."),
            name.hasSuffix(".rxdata") || name.hasSuffix(".rvdata") || name.hasSuffix(".rvdata2")
        {
            return .extract
        }
        if entry.isIn("graphics", "titles"), entry.isPicture { return .extract }
        return .skip
    }

    func validateMarkedRoot(marker: String) throws {
        if let version = Self.rgssVersion(fromArchive: marker) {
            try checkSupport(version)
        }
    }

    func validateGameRoot(_ root: URL, fetch: (String) throws -> Void) throws {
        typealias ImportError = GameImportValidator.ImportError
        guard let items = try? FileManager.default.contentsOfDirectory(atPath: root.path) else {
            throw ImportError.notAGame
        }

        // The scripts of a game with an RGSS archive are inside the
        // archive, and only the version can be checked without a key.
        if let version = items.compactMap(Self.rgssVersion(fromArchive:)).min(by: {
            $0.rawValue < $1.rawValue
        }) {
            try checkSupport(version)
            return
        }

        var scriptsPath: String?
        var version: RGSSVersion?
        for item in items where item.lowercased().hasSuffix(".ini") {
            if let (iniVersion, path) = Self.iniScripts(root.appendingPathComponent(item)) {
                version = iniVersion
                scriptsPath = path
                break
            }
        }

        // Without a customScript and without a usable .ini, the engine
        // does not know where the scripts are and fails at launch.
        var customScript: String?
        if items.contains(where: { $0.lowercased() == "mkxp.json" }) {
            customScript = Self.customScriptPath(root)
            if scriptsPath == nil, customScript == nil { throw ImportError.notAGame }
            if scriptsPath == nil { version = Self.rgssVersionFromMkxpJson(root) }
        }

        if let version { try checkSupport(version) }

        // Game.ini uses Windows paths.
        if let scriptsPath = scriptsPath?.replacingOccurrences(of: "\\", with: "/") {
            try fetch(scriptsPath)
            try Self.checkScriptsFile(at: root, path: scriptsPath)
            return
        }
        if let customScript = customScript?.replacingOccurrences(of: "\\", with: "/") {
            try fetch(customScript)
            guard FileManager.default.fileExists(atPath: root.appendingPathComponent(customScript).path)
            else { throw ImportError.missingScripts(customScript) }
            return
        }
        throw ImportError.notAGame
    }

    func title(at root: URL) -> String? {
        GameINI.gameTitle(at: root)
    }

    func titlePicture(at root: URL) -> URL? {
        GameCores.firstTitlesPicture(in: root)
    }

    var joiPlayTypes: Set<String> { ["rpgmxp", "rpgmvx", "rpgmvxace", "mkxp-z"] }
    var joiPlayGames: String? { String(localized: "RPG Maker XP, VX, VX Ace, and mkxp-z games") }

    /// A replacement keeps the user's settings. A fresh import pins
    /// Modern when the scan finds Ruby 3 scripts, and for a JoiPlay
    /// archive made for mkxp-z, which ships Ruby 3 scripts.
    func didImport(_ container: GameContainer, from source: ImportSource, replacing: Bool) {
        let profile = MkxpProfile.load(for: container, rescan: true)
        guard !replacing else { return }
        let modern: Bool
        switch source {
        case .folder: modern = profile.ruby.modernScripts
        case .archive: modern = false
        case .joiPlay(let type): modern = type == "mkxp-z" || profile.ruby.modernScripts
        }
        guard modern else { return }
        let stateDirectory = container.ensureEmpoStateDirectory()
        var settings = MkxpSettings.load(from: stateDirectory)
        settings.useModernRuby = true
        settings.save(to: stateDirectory)
    }

    // MARK: - Launch

    func prepareLaunch(_ container: GameContainer) async {
        _ = await MkxpGameSoundFont.search(in: container)
    }

    func launch(_ container: GameContainer) -> [CoreSetting] {
        Self.migrateOldSettings(in: container)
        let settings = MkxpSettings.load(from: container.empoStateURL)
        let profile = MkxpProfile.load(for: container)
        let ruby = settings.rubyVersionOverride ?? profile.ruby.code
        let modern = settings.useModernRuby ?? profile.ruby.modernScripts
        let inGameKeyboard =
            settings.useInGameKeyboard
            ?? PokemonEssentialsDetection.detect(
                in: container.gameURL, stateDirectory: container.empoStateURL)

        let shared = GameSettings.load(from: container.empoStateURL)
        let overlay = ManagedMkxpConfig.overlayJSONString(
            gameDirectory: container.gameURL,
            stateDirectory: container.empoStateURL,
            overrides: MkxpEngineValues(
                smoothScaling: shared.smoothScaling,
                fixedAspectRatio: shared.fixedAspectRatio
            ),
            midiSoundFont: settings.midiSoundFont(
                for: container, gameSoundFont: MkxpGameSoundFont.url(in: container)),
            rtpFolders: (GameRTPRequirement.detect(at: container.gameURL)?.knownPackages ?? [])
                .filter(RTPLibrary.isInstalled).map { RTPLibrary.folderURL($0).path },
            onUnparseableOverlay: { NSLog($0) }
        )
        if let overlay {
            logConfigOverlay(overlay, container: container)
        }
        return [
            // The core has no native Ruby 3.0 any more. It runs 3.0 games on 3.1.
            CoreSetting(GAMECORE_SETTING_RUBY_VERSION, ruby == 30 ? "31" : String(ruby)),
            CoreSetting(GAMECORE_SETTING_SYNTAX_TRANSFORM, modern ? "modern" : "legacy"),
            CoreSetting(GAMECORE_SETTING_POSTLOAD_SCRIPTS, settings.postloadScriptsEnabled),
            CoreSetting(GAMECORE_SETTING_IN_GAME_KEYBOARD, inGameKeyboard),
            CoreSetting(GAMECORE_SETTING_JOIPLAY_COMPAT, settings.joiplayCompatEnabled),
            CoreSetting(GAMECORE_SETTING_NETWORK_ENABLED, settings.networkAccessEnabled),
            CoreSetting(GAMECORE_SETTING_CONFIG_OVERLAY, overlay ?? ""),
        ]
    }

    private func logConfigOverlay(
        _ overlayJSON: String,
        container: GameContainer
    ) {
        let logsDir = container.ensureLogsDirectory()
        let path = logsDir.appendingPathComponent("engine-config.log").path
        let line = "engine-config: \(overlayJSON)\n"
        if FileManager.default.fileExists(atPath: path),
            let data = line.data(using: .utf8),
            let handle = FileHandle(forWritingAtPath: path)
        {
            defer { try? handle.close() }
            _ = try? handle.seekToEnd()
            _ = try? handle.write(contentsOf: data)
        } else {
            try? line.write(toFile: path, atomically: true, encoding: .utf8)
        }
    }

    func launchWarning(for container: GameContainer, gameTitle: String) -> LaunchWarning? {
        guard let requirement = GameRTPRequirement.detect(at: container.gameURL) else { return nil }
        let missing = requirement.missingNames(isInstalled: RTPLibrary.isInstalled)
        guard !missing.isEmpty else { return nil }
        return LaunchWarning(
            title: String(localized: "This game needs extra RPG Maker files"),
            message: String(
                localized: """
                    "\(gameTitle)" needs shared \(missing.formatted(.list(type: .and))) \
                    files that don't come with it. Without them, the game may not start, or pictures \
                    and sounds may be missing.
                    """,
                comment:
                    "The first placeholder is the game title. The second names RPG Maker versions, such as RPG Maker VX Ace."
            ),
            confirm: String(localized: "Play anyway"),
            offersRTPFiles: requirement.knownPackages.contains { !RTPLibrary.isInstalled($0) })
    }

    // MARK: - Settings and info

    @MainActor func makeSettings(for container: GameContainer) -> (any CoreSettings)? {
        Self.migrateOldSettings(in: container)
        return MkxpSettingsState(container: container)
    }

    @MainActor func launchedSettings(for container: GameContainer) -> (any CoreLaunchedSettings)? {
        Self.migrateOldSettings(in: container)
        return MkxpLaunchedSettings(container: container)
    }

    /// Older builds kept the engine settings in `game_settings.json`.
    private static func migrateOldSettings(in container: GameContainer) {
        let stateDirectory = container.empoStateURL
        ManagedMkxpConfig.migrateLegacyEngineSettingsIfNeeded(
            stateDirectory: stateDirectory,
            gameDirectory: container.gameURL
        )
        ManagedMkxpConfig.removeLegacyEngineConfigDirectory(in: stateDirectory)
    }

    /// Desktop mkxp-z keeps saves in `SDL_GetPrefPath(dataPathOrg,
    /// dataPathApp)`, so fan games share saves across versions.
    func sharedDataFolder(for container: GameContainer) -> [String]? {
        // The migration can rewrite `EmpoState/mkxp.json`, which holds
        // `dataPathOrg` and `dataPathApp`.
        Self.migrateOldSettings(in: container)
        return ManagedMkxpConfig.readDataPath(
            stateDirectory: container.empoStateURL,
            gameDirectory: container.gameURL
        ).sharedDirectoryComponents(
            iniTitleFallback: GameINI.gameTitle(at: container.gameURL),
            folderNameFallback: container.folderName
        )
    }

    func displayDefaults(for container: GameContainer) -> GameDisplayDefaults {
        let defaults = ManagedMkxpConfig.readGameDefaults(from: container.gameURL)
        return GameDisplayDefaults(
            smoothScaling: defaults.smoothScaling,
            fixedAspectRatio: defaults.fixedAspectRatio,
            unreadable: ManagedMkxpConfig.isDevConfigUnparseable(gameDirectory: container.gameURL)
        )
    }

    @MainActor func settingsPage(_ model: GameSettingsModel) -> AnyView {
        // `makeSettings(for:)` always makes this type.
        guard let state = model.coreSettings as? MkxpSettingsState else { return AnyView(EmptyView()) }
        return AnyView(MkxpSettingsPage(model: model, state: state))
    }

    func madeWith(at root: URL) -> String {
        switch MkxpRuntimeProbe.rgssVersion(in: root) {
        case 1: "RPG Maker XP"
        case 2: "RPG Maker VX"
        case 3: "RPG Maker VX Ace"
        default: madeWith
        }
    }

    /// "Ruby (bundled)" is the Ruby that the game's own DLL carries.
    /// "Ruby (runtime)" is the Ruby in this core that runs the game.
    func infoRows(for container: GameContainer) async -> [InfoRow] {
        await Task.detached(priority: .utility) {
            let gameURL = container.gameURL
            var rows = [
                InfoRow(
                    label: String(
                        localized: "RGSS version",
                        comment: "Game info row. RGSS is the RPG Maker script system."),
                    value: MkxpRuntimeProbe.rgssVersion(in: gameURL).map { "RGSS\($0)" })
            ]
            if let bundled = MkxpRuntimeProbe.bundledRubyVersion(in: gameURL) {
                rows.append(
                    InfoRow(
                        label: String(
                            localized: "Ruby (bundled)",
                            comment: "Game info row: the Ruby version that ships with the game."),
                        value: bundled))
            }
            let code =
                MkxpSettings.load(from: container.empoStateURL).rubyVersionOverride
                ?? MkxpProfile.load(for: container).ruby.code
            rows.append(
                InfoRow(
                    label: String(
                        localized: "Ruby (runtime)",
                        comment: "Game info row: the Ruby version Empo runs the game with."),
                    value: MkxpRuntimeProbe.coreRubyVersion(forCode: code)))
            return rows
        }.value
    }

    // MARK: - RGSS files

    private enum RGSSVersion: Int {
        case xp = 1
        case vx = 2
        case vxAce = 3
    }

    private func checkSupport(_ version: RGSSVersion) throws {
        let mask = rgssVersionMask
        // The files are still a game when this build has no RPG Maker
        // core. ImportPipeline and GameLibraryView name the missing core.
        guard mask != 0, mask & (1 << (version.rawValue - 1)) == 0 else { return }
        let label: String
        switch version {
        case .xp: label = "RPG Maker XP (RGSS1)"
        case .vx: label = "RPG Maker VX (RGSS2)"
        case .vxAce: label = "RPG Maker VX Ace (RGSS3)"
        }
        throw GameImportValidator.ImportError.unsupportedRuntime(
            String(
                localized: "This game requires \(label). Empo does not support it right now.",
                comment: "The placeholder is an RPG Maker version, such as RPG Maker XP (RGSS1)."))
    }

    private static func rgssVersion(fromArchive name: String) -> RGSSVersion? {
        let lower = name.lowercased()
        if lower.hasSuffix(".rgssad") { return .xp }
        if lower.hasSuffix(".rgss2a") { return .vx }
        if lower.hasSuffix(".rgss3a") { return .vxAce }
        return nil
    }

    private static func rgssVersionFromMkxpJson(_ root: URL) -> RGSSVersion? {
        (mkxpJson(root)?["rgssVersion"] as? Int).flatMap(RGSSVersion.init(rawValue:))
    }

    private static func customScriptPath(_ root: URL) -> String? {
        guard let script = mkxpJson(root)?["customScript"] as? String, !script.isEmpty else { return nil }
        return script
    }

    private static func mkxpJson(_ root: URL) -> [String: Any]? {
        guard let data = try? Data(contentsOf: root.appendingPathComponent("mkxp.json")) else { return nil }
        return try? JSONSerialization.jsonObject(with: data) as? [String: Any]
    }

    /// The RGSS version and the raw `Scripts=` path of the `[Game]`
    /// section.
    private static func iniScripts(_ iniURL: URL) -> (RGSSVersion, String)? {
        guard let value = GameINI.parseINIValue(in: iniURL, section: "game", key: "scripts") else {
            return nil
        }
        let lower = value.lowercased()
        if lower.hasSuffix(".rvdata2") { return (.vxAce, value) }
        if lower.hasSuffix(".rvdata") { return (.vx, value) }
        return (.xp, value)
    }

    /// A scripts file is a Ruby Marshal dump of an Array: version bytes
    /// 04 08, then the type tag 5B.
    private static func checkScriptsFile(at root: URL, path: String) throws {
        typealias ImportError = GameImportValidator.ImportError
        let fileURL = root.appendingPathComponent(path)
        guard FileManager.default.fileExists(atPath: fileURL.path) else {
            throw ImportError.missingScripts(path)
        }
        guard let handle = FileHandle(forReadingAtPath: fileURL.path) else {
            throw ImportError.invalidScripts(path)
        }
        defer { try? handle.close() }
        guard let header = try? handle.read(upToCount: 3), header == Data([0x04, 0x08, 0x5B]) else {
            throw ImportError.invalidScripts(path)
        }
    }
}
