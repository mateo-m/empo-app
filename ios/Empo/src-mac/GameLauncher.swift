// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Mateo M. Additional terms apply: see ADDITIONAL-TERMS.md.

import AppKit
import GameProbe
import Observation
import SwiftUI

/// Starts each game in an Empo Player process of its own, and records
/// its play time.
///
/// Empo Player has the inherit entitlement, so a child that Process
/// starts runs in Empo's sandbox and container. The games' saves stay
/// in Empo's container, as on iOS.
@MainActor @Observable
final class GameLauncher {
    static let shared = GameLauncher()

    /// A game that could not start, or that stopped by a crash.
    struct Failure: Identifiable {
        let id = UUID()
        let title: String
        /// The session's debug log, when debug logs are on.
        let logURL: URL?
    }

    /// The library window shows each one in a dialog, then removes it.
    var failures: [Failure] = []

    private struct Session {
        let gameID: String
        let gameTitle: String
        let container: GameContainer
        let launchedSettings: LaunchedSettings
        let crashRuby: GameCrashDetail.RubyVersion?
        let manifestBindings: BindingMap?
        let process: Process
        let logger: SessionLogger
        let liveChanges: FileHandle
        /// A write to a full pipe waits until Empo Player reads, so the
        /// writes run here and not on the main thread.
        let liveChangesQueue = DispatchQueue(label: "sh.mateo.empo.live-settings")
        var showedError = false
        var saveLoad: SaveLoad?

        @MainActor var reportedGame: ErrorReports.Game? { logger.logURL.map { (gameTitle, $0) } }

        /// No event on Mac gives the memory and the heat before the end,
        /// so they come from the moment of the report.
        @MainActor func reportCrash(end: GameCrashEnd) {
            ErrorReports.gameCrash(
                game: reportedGame, saveLoad: saveLoad, end: end,
                detail: GameCrashDetail(runner: nil, ruby: crashRuby, resources: .read(), memoryWarning: nil))
        }
    }

    private var sessions: [String: Session] = [:]
    /// Games in the wait before their session starts. A delete or an
    /// import in that wait would change the folder that the start reads.
    private var startingGameIDs: Set<String> = []

    private var asksToQuit = false

    private init() {
        NotificationCenter.default.addObserver(forName: .bindingsDidChange, object: nil, queue: .main) { _ in
            MainActor.assumeIsolated { GameLauncher.shared.sendLiveSettings() }
        }
    }

    private static let playerAppURL = Bundle.main.bundleURL
        .appendingPathComponent("Contents/Helpers/Empo Player.app")
    private static let playerURL = playerAppURL.appendingPathComponent("Contents/MacOS/Empo Player")

    /// scripts/package-mac.sh starts the built app with it.
    static let checkCoresArgument = "--check-cores"

    /// Starts Empo Player once for each core in the app, the way `play`
    /// does, and asks it to open the core. False when one does not open.
    static func checkCores() -> Bool {
        let cores = GameCores.inThisBuild
        var passed = !cores.isEmpty
        for core in cores {
            guard let url = core.binaryURL else { continue }
            let process = Process()
            process.executableURL = playerURL
            process.arguments = [PlayerLaunch.checkCoreArgument, url.path]
            do {
                try process.run()
                process.waitUntilExit()
            } catch {
                print("\(core.framework): Empo Player did not start: \(error)")
                passed = false
                continue
            }
            let opened = process.terminationReason == .exit && process.terminationStatus == 0
            print(
                "\(core.framework): \(opened ? "opens" : "does not open (status \(process.terminationStatus))")"
            )
            passed = passed && opened
        }
        return passed
    }

    func isPlaying(_ game: GameEntry) -> Bool {
        sessions[game.id] != nil || startingGameIDs.contains(game.id)
    }

    /// Nil when the game does not run.
    func launchedSettings(of game: GameEntry) -> LaunchedSettings? { sessions[game.id]?.launchedSettings }

    var playingGameIDs: [String] { Array(sessions.keys) + startingGameIDs }

    func play(_ game: GameEntry) async throws {
        if let session = sessions[game.id] {
            NSRunningApplication(processIdentifier: session.process.processIdentifier)?
                .activate(from: .current)
            return
        }
        guard startingGameIDs.insert(game.id).inserted else { return }
        defer { startingGameIDs.remove(game.id) }
        let start = try await GameStart(game: game)
        DataDirectory.ensureFontsRoot()

        let logger = SessionLogger()
        logger.onPlayTimeFlushed = { GameLibrary.shared.refreshGameEntry(id: $0) }
        logger.openDebugLog(
            for: game, container: start.container, core: start.core, enabled: AppSettings.shared.debugLogs)
        let coreSettings = start.core.launch(start.container)

        let manifestBindings = Self.loadManifestBindings(of: start.container)
        let launch = PlayerLaunch(
            title: game.title,
            corePath: start.coreBinaryURL.path,
            gamePath: game.path,
            userDataDirectory: start.userDataDirectory?.path,
            fontsDirectory: DataDirectory.fontsRootURL.path,
            verticalAlignment: (start.settings.verticalAlignment ?? GameConfigDefaults.engineVerticalAlignment)
                .bridgeValue,
            fixedAspectRatio: start.settings.fixedAspectRatio
                ?? start.core.displayDefaults(for: start.container).fixedAspectRatio
                ?? GameConfigDefaults.engineFixedAspectRatio,
            settings: coreSettings,
            debugLogPath: logger.logURL?.path,
            caBundlePath: CABundleStore.effectivePath,
            iconPath: game.artworkPath,
            supportsCheats: start.core.supportsCheats,
            canKillSession: start.core.canKillSession,
            live: Self.liveSettings(of: start.container, manifest: manifestBindings))

        let process = Process()
        process.executableURL = Self.playerURL
        process.arguments = try launch.arguments()
        let messages = Pipe()
        process.standardOutput = messages
        let liveChanges = Pipe()
        process.standardInput = liveChanges
        // A write after the game ended fails with EPIPE, not with a
        // SIGPIPE that ends Empo.
        _ = fcntl(liveChanges.fileHandleForWriting.fileDescriptor, F_SETNOSIGPIPE, 1)
        let (exited, exit) = AsyncStream<Void>.makeStream()
        process.terminationHandler = { _ in exit.finish() }
        // Without this, Empo stays in front when a controller starts the game.
        if let player = Bundle(url: Self.playerAppURL)?.bundleIdentifier {
            NSApp.yieldActivation(toApplicationWithBundleIdentifier: player)
        }
        try process.run()
        logger.beginSession(for: game, container: start.container)
        logger.note("\(game.title) starts on \(start.core.framework) \(start.core.version) in Empo Player")
        sessions[game.id] = Session(
            gameID: game.id, gameTitle: game.title, container: start.container,
            launchedSettings: start.launchedSettings,
            crashRuby: .init(core: start.core, launched: start.launchedSettings, coreSettings: coreSettings),
            manifestBindings: manifestBindings,
            process: process, logger: logger, liveChanges: liveChanges.fileHandleForWriting,
            saveLoad: start.core.reportsSaveLoads ? .never : nil)
        Task { [weak self] in
            do {
                for try await line in messages.fileHandleForReading.bytes.lines {
                    self?.received(line, from: process)
                }
            } catch {
                logger.note("Empo cannot read the messages of Empo Player: \(error)")
            }
            // The last messages can come after the exit, and the crash
            // report needs them.
            for await _ in exited {}
            self?.ended(process)
        }
    }

    private static func loadManifestBindings(of container: GameContainer) -> BindingMap? {
        guard let outcome = ControlsManifestLoader.load(gameRoot: container.gameURL) else { return nil }
        for line in outcome.logLines {
            container.appendLogLine(line, fileName: UserControlsFile.logFileName)
        }
        return outcome.result.manifest?.bindings
    }

    func sendLiveSettings() {
        for session in sessions.values {
            let live = Self.liveSettings(of: session.container, manifest: session.manifestBindings)
            guard let line = try? JSONEncoder().encode(live) else { continue }
            let (handle, logger) = (session.liveChanges, session.logger)
            session.liveChangesQueue.async {
                do {
                    try handle.write(contentsOf: line + Data("\n".utf8))
                } catch {
                    Task { @MainActor in
                        logger.note("Empo cannot send the new settings to Empo Player: \(error)")
                    }
                }
            }
        }
    }

    private static func liveSettings(of container: GameContainer, manifest: BindingMap?) -> PlayerLiveSettings
    {
        PlayerLiveSettings(
            bindingLayers: BindingLayers.overrideLayers(for: container, manifest: manifest),
            fastForwardMultiplier: FastForwardArbiter.usableMultiplier(
                GameSettings.load(from: container.empoStateURL).speedMultiplier),
            controllerMappings: SDLControllers.savedMappingLines())
    }

    private func session(of process: Process) -> Session? {
        sessions.values.first { $0.process === process }
    }

    private func entry(_ session: Session) -> GameEntry? {
        GameLibrary.shared.games.first { $0.id == session.gameID }
    }

    /// The SessionLogger timer runs only while the game is not paused,
    /// as on iOS.
    private func received(_ line: String, from process: Process) {
        guard let session = session(of: process),
            let message = try? JSONDecoder().decode(PlayerMessage.self, from: Data(line.utf8))
        else { return }
        switch message {
        case .paused:
            session.logger.recordSessionPlayTime()
        case .resumed:
            if let game = entry(session) { session.logger.resumeSessionTiming(for: game) }
        case .error(let text?):
            sessions[session.gameID]?.showedError = true
            ErrorReports.gameError(text, game: session.reportedGame, saveLoad: session.saveLoad)
        case .error(nil):
            sessions[session.gameID]?.showedError = true
            session.reportCrash(end: .game)
        case .info(let text):
            ErrorReports.gameMessage(text, game: session.reportedGame, saveLoad: session.saveLoad)
        case .saveLoaded:
            sessions[session.gameID]?.saveLoad = .at(.now)
        case .saveRepaired(let detail):
            session.logger.note("The engine repaired a save: \(detail)")
            ErrorReports.saveRepaired(detail, game: session.reportedGame, saveLoad: session.saveLoad)
        case .windowsFunctionMissing(let name):
            ErrorReports.windowsFunctionMissing(name, game: session.reportedGame)
        case .gameRestarted(let atTitle, let stop):
            session.logger.note(
                "The game started again \(atTitle ? "at its title screen" : "at its resume point"): \(stop)")
            ErrorReports.gameRestarted(atTitle: atTitle, stop: stop, game: session.reportedGame)
        }
    }

    private func ended(_ process: Process) {
        guard let session = session(of: process) else { return }
        sessions.removeValue(forKey: session.gameID)
        let status = process.terminationStatus
        let crashed = process.terminationReason == .uncaughtSignal
        session.logger.note("Empo Player ended with \(crashed ? "signal" : "status") \(status)")
        if !crashed, status == 64 {
            session.logger.note("Empo Player could not read the launch data from Empo")
        }
        session.logger.recordSessionPlayTime()
        guard crashed || ![0, 128 + SIGTERM].contains(status) else { return }
        // 64: the launch data was wrong. 70: the core did not open.
        let couldNotStart = !crashed && [64, 70].contains(status)
        if !couldNotStart, !session.showedError {
            session.reportCrash(end: .player(crashed ? .signal(status) : .status(status)))
        }
        let title =
            couldNotStart
            ? String(localized: "\"\(session.gameTitle)\" couldn't start")
            : String(localized: "\"\(session.gameTitle)\" quit unexpectedly")
        failures.append(Failure(title: title, logURL: session.logger.logURL))
    }

    /// Asks before quit closes the open games, unless the user turned
    /// that off in Settings.
    func confirmQuit() -> NSApplication.TerminateReply {
        guard !asksToQuit else { return .terminateCancel }
        if !sessions.isEmpty, !AppSettings.shared.quitClosesGamesWithoutAsking {
            var quits = false
            asksToQuit = true
            defer { asksToQuit = false }
            EmpoDialog(
                "Quit \(AppInfo.name)?", emblem: "power",
                message: Text(
                    "\(sessions.count) open games will close too. Progress you haven't saved will be lost."
                )
            ) {
                Button("Cancel", role: .cancel) {}
                Button("Quit", role: .destructive) { quits = true }
            }.runModal()
            guard quits else { return .terminateCancel }
        }
        for session in sessions.values {
            session.logger.recordSessionPlayTime()
            session.process.terminate()
        }
        sessions.removeAll()
        return .terminateNow
    }
}
