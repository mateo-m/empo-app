// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Mateo M. Additional terms apply: see ADDITIONAL-TERMS.md.

import Foundation
import GameProbe
import Observation
import SwiftUI

enum GamePhase: Equatable {
    case loading
    case playing
    /// The game closed itself, or stopped with an error. `started` is
    /// false when that happened before its first frame.
    /// `GameLoadingView` says which.
    case ended(clean: Bool, started: Bool)
}

struct ShownError: Identifiable, Equatable {
    let id = UUID()
    let message: String
    var gameDidNotStart = false
}

struct GameMessage: Identifiable, Equatable {
    let id = UUID()
    let text: String
}

@MainActor @Observable
class AppState {
    static let shared = AppState()

    var phase: GamePhase?
    var selectedGame: GameEntry?
    private(set) var launchedSettings: LaunchedSettings?
    var shownError: ShownError?
    /// A script error also ends the game without a clean exit.
    private var sessionShowedError = false
    /// A deliberate in-game dialog (Ruby `msgbox` / `p`), not an error.
    /// The core blocks its game thread until the user dismisses
    /// RootView's info alert. The game then
    /// continues to run, so the alert shows no restart framing.
    var infoMessage: GameMessage?
    @ObservationIgnored private var saveLoad: SaveLoad?
    var engineReady = false
    /// The latest release-check result for sideload/dev builds.
    /// `RootView` fills it at launch. Settings and the library banner
    /// read it.
    var updateStatus: UpdateChecker.Status = .unknown
    /// True when the user dismissed the library update banner.
    /// Applies to this launch only.
    var updateBannerDismissed = false

    // Assigned in init AFTER the container migration runs:
    // `EngineSessionCoordinator.init` builds a `CrashTracker`,
    // which scans containers for `.session-active` markers.
    // Initializing it at the declaration would run that scan over
    // the un-migrated legacy tree - the marker's container gets
    // renamed or quarantined a moment later and the recovery
    // consume step then misses it.
    private let session: EngineSessionCoordinator

    var pendingCrashRecovery: Bool { session.pendingCrashRecovery }

    /// Only the newest check may set `updateStatus`: an older check can
    /// finish last.
    @ObservationIgnored private var updateCheckGeneration = 0

    func checkForUpdatesIfStale() async {
        await checkForUpdates(UpdateChecker.checkIfStale)
    }

    func checkForUpdatesNow() async {
        await checkForUpdates(UpdateChecker.checkNow)
    }

    private func checkForUpdates(_ check: () async -> UpdateChecker.Status) async {
        guard UpdateChecker.isSideloadBuild else { return }
        updateCheckGeneration += 1
        let generation = updateCheckGeneration
        updateStatus = .checking
        let result = await check()
        guard generation == updateCheckGeneration else { return }
        withAnimation(Motion.standard) {
            updateStatus = result
        }
    }

    private init() {
        GameContainerMigration.migrateLegacyContainersIfNeeded()
        SaveMigration.migrateAllDiscoveredGamesIfNeeded()
        DataDirectory.healPreLiteralChainsAtLaunch()
        DataDirectory.removeEmptyFolders()
        session = EngineSessionCoordinator.shared
        session.delegate = self
    }

    /// True when the game resumes or starts to launch. The library
    /// opens the loading screen only then.
    func selectGame(_ game: GameEntry) -> Bool {
        let pauseManager = PauseManager.shared
        if let paused = pauseManager.pausedGame, paused.id == game.id {
            resumePausedGame()
            return true
        }

        guard phase == nil, pauseManager.pausedGame == nil, resumeTask == nil, launchTask == nil
        else { return false }
        // The hard stop of 7.6 ends a restore in flight before the
        // launch moves saves, makes folders, or reads the settings.
        // The hold starts before the task, because a restore that
        // waits on its manifest can resume first.
        RestoreCoordinator.shared.gameLaunchBegins()
        launchTask = Task { @MainActor [weak self] in
            await RestoreCoordinator.shared.stopForGameLaunch()
            // `launch` sets the session game, which holds restores
            // off from then on.
            defer { RestoreCoordinator.shared.gameLaunchEnds() }
            guard let self else { return }
            // `selectGame` refuses a second start until this one opens its core.
            defer { launchTask = nil }
            guard phase == nil, PauseManager.shared.pausedGame == nil else { return }
            await launch(game)
        }
        return true
    }

    private func launch(_ game: GameEntry) async {
        startingGameID = game.id
        defer { startingGameID = nil }
        let start: GameStart
        do {
            start = try await GameStart(game: game)
            // RootView writes the background marker only when the app leaves the screen. A core
            // that starts after that has no marker, so iOS ending the app reads as a game crash.
            guard UIApplication.shared.applicationState != .background else { return }
            try session.openCore(start.core, binary: start.coreBinaryURL)
        } catch is CancellationError {
            return
        } catch {
            shownError = ShownError(message: error.localizedDescription, gameDidNotStart: true)
            return
        }
        selectedGame = game
        launchedSettings = start.launchedSettings
        // Bind the controls layout to this game so edits during play
        // persist to this game's layout profile.
        ControlsLayout.shared.switchGame(
            id: game.id, container: start.container, title: game.title,
            keys: start.core.defaultKeys(forGameAt: start.container.gameURL))
        PauseManager.shared.reset()
        sessionShowedError = false
        saveLoad = start.core.reportsSaveLoads ? .never : nil
        phase = .loading

        session.configureEngine(
            GameSession.LaunchInput(
                game: game,
                container: start.container,
                userDataDir: start.userDataDirectory,
                core: start.core,
                launchedSettings: start.launchedSettings,
                debugLogsEnabled: AppSettings.shared.debugLogs
            )
        )

        // The hop to the next main-actor turn lets SwiftUI commit
        // `phase = .loading` before the engine takes the path.
        Task { @MainActor in
            session.launchGamePath(game.path)
        }
    }

    /// True when the paused game can end, so another game can start
    /// in its place (`ios/Empo/docs/multi-session.md`).
    var canKillPausedGame: Bool {
        PauseManager.shared.pausedGame != nil && session.canEndGame
    }

    func killPausedGame() {
        guard canKillPausedGame, let paused = PauseManager.shared.pausedGame else { return }
        session.note("The paused game closes.")
        session.killSession(of: paused)
        clearEndedGame()
    }

    /// True when the RGSS thread did not ack a termination request in
    /// time. Ruby is then in an unrecoverable state. The single-thread
    /// engine architecture cannot respawn the VM in place, so the only
    /// way out is for the user to close and reopen the app manually.
    /// We do not call `exit()`, per App Store guideline 2.5.1.
    var engineHung: Bool {
        EmpoCoreIsOpen() != 0 && gamecore_isEngineHung() != 0
    }

    /// The game whose start reads its folder before `selectedGame` is set.
    private(set) var startingGameID: String?

    /// No core runs yet while the start searches the game folder.
    var isBeforeCore: Bool { phase == nil && isLaunching }

    func cancelLoading() {
        if isBeforeCore {
            launchTask?.cancel()
            return
        }
        guard session.canEndGame, phase == .loading else { return }
        session.note("The player stopped the loading.")
        session.recordSessionPlayTime()
        session.killSession(of: selectedGame)
        clearEndedGame()
        phase = nil
    }

    /// A hung core cannot pause, so its process ends at once.
    func endStuckGame() {
        guard session.canEndGame else { return }
        session.note("The game stopped responding, and Empo ended it.")
        session.recordSessionPlayTime()
        session.killSession(of: activeSessionGame)
        clearEndedGame()
        phase = nil
    }

    /// True when the game ended and can leave the app, so the user
    /// can go back to the library and start another game.
    var canLeaveEndedGame: Bool {
        guard case .ended = phase else { return false }
        return session.canEndGame
    }

    func leaveEndedGame() {
        guard canLeaveEndedGame else { return }
        session.killSession(of: nil)
        phase = nil
    }

    @ObservationIgnored private var quitOnPause = false
    @ObservationIgnored private var quitTask: Task<Void, Never>?
    @ObservationIgnored private var resumeTask: Task<Void, Never>?
    private var launchTask: Task<Void, Never>?
    var isLaunching: Bool { launchTask != nil }

    /// Pauses the game, so the library comes back the same way, and
    /// kills it once the core says it paused. The game is never marked
    /// paused: the library draws that mark at once, and a mark cleared
    /// in the same turn stayed on the Continue playing card.
    var canQuitGame: Bool {
        phase == .playing && session.canEndGame
    }

    func quitGame() {
        guard canQuitGame else { return }
        quitOnPause = true
        requestPause()
        // A Ruby game pauses only between two frames, so a game that
        // runs a long script does not pause. Ending it then could cut a
        // save that it is writing, so the quit stops, and a later pause
        // only pauses.
        quitTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(2))
            guard let self, !Task.isCancelled, quitOnPause else { return }
            session.note("The game did not pause in time, and the quit stopped.")
            quitOnPause = false
        }
    }

    private var activeSessionGame: GameEntry? {
        selectedGame ?? PauseManager.shared.pausedGame
    }

    func consumeCrashRecovery() {
        if let ended = session.consumeBackgroundEnd() {
            ErrorReports.backgroundEnd(ended, endedProcess: .empo, game: reportedGame)
        }
        if let recovery = session.consumeCrashRecovery() {
            ErrorReports.gameCrash(game: reportedGame, saveLoad: nil, end: .empo, detail: recovery.detail)
            shownError = ShownError(message: recovery.message)
        }
    }

    // MARK: - Pause lifecycle

    /// Toggle the pause menu. Same path as the on-screen pause control (SPEC section 8).
    func togglePauseMenu() {
        if PauseManager.shared.pausedGame != nil {
            resumePausedGame()
        } else {
            requestPause()
        }
    }

    func requestPause() {
        // Pause graduated from experimental in May 2026. It is
        // always enabled. The only gate is "a game is playing."
        guard phase == .playing else { return }
        // Pause is the only return-to-library path. Flush play time
        // here so last-played and totals update even though the
        // engine keeps running.
        session.recordSessionPlayTime()
        // The runtime watch of SPEC 3.6 reads here too. The pause is
        // the only way back to the library, so it is the last point
        // the app controls before the user may close it.
        GameSaveWatch.shared.takeReading()
        EngineState.shared.pauseRequest = .user
        session.requestPause()
    }

    /// The bridge's paused callback calls this on the main thread.
    /// A background pause stays silent with no UI transition. A
    /// callback with no request is late: the app returned first.
    func handlePause(snapshot: UIImage?) {
        guard phase == .playing, EngineState.shared.pauseRequest == .user else { return }
        EngineState.shared.pauseRequest = nil
        if quitOnPause {
            session.note("The player quit the game.")
            let game = selectedGame
            // The phase changes first, in the same transaction. A change
            // made before an animated phase change makes SwiftUI draw
            // inside the phase's willSet, with `.playing`, and the screen
            // can keep the game controls after the quit.
            withAnimation(Motion.snappy) {
                phase = nil
                session.killSession(of: game)
                clearEndedGame()
            }
            return
        }
        let pm = PauseManager.shared
        withAnimation(Motion.snappy) {
            phase = nil
            pm.pauseSnapshot = snapshot
            pm.pausedGame = selectedGame
        }
        // A close from the app switcher can come with no background
        // event, and the library tells the user to close Empo there to
        // leave a paused Ruby game.
        if let container = selectedGame?.container {
            session.clearCrashMarker(for: container)
        }
    }

    /// We delay the phase change so the hero zoom animation plays
    /// while the library is still visible. The snapshot stays alive.
    /// PlayerView picks it up as a fade-out overlay, so there is no
    /// flash at handoff.
    ///
    /// A teardown cancels `resumeTask`, so a session that ends
    /// mid-resume does not put the app back into .playing with no
    /// game loaded.
    func resumePausedGame() {
        let pm = PauseManager.shared
        guard pm.pausedGame != nil else { return }
        pm.pausedGame = nil
        pm.snapshotCanFade = false
        if let container = selectedGame?.container {
            session.restoreCrashMarker(for: container)
        }
        session.requestResume()
        session.resumeSessionTiming(for: activeSessionGame)

        resumeTask = Task { @MainActor [weak self] in
            try? await Task.sleep(for: .milliseconds(350))
            guard let self, !Task.isCancelled else { return }
            self.resumeTask = nil
            self.phase = .playing
            AppWindow.resignKeyToGame()
            // The frame-rendered callback in EngineSessionCoordinator
            // also flips `snapshotCanFade` once the engine has drawn
            // a real frame. This timed fallback guarantees the
            // snapshot fades out even when the callback is late.
            try? await Task.sleep(for: .milliseconds(300))
            pm.snapshotCanFade = true
        }
    }

    func clearCrashMarker() {
        guard let container = selectedGame?.container else { return }
        session.clearCrashMarker(for: container)
    }

    /// A Pokémon Essentials game prints a caught error and keeps
    /// running after the alert closes. Call this before the core
    /// resumes, so a crash right after the alert still leaves a mark.
    func restoreCrashMarker() {
        guard phase == .loading || phase == .playing || resumeTask != nil, !alertHoldsGame, !engineHung,
            !errorStoppedTheStart, let container = selectedGame?.container
        else { return }
        session.restoreCrashMarker(for: container)
    }

    /// The error already went out as a report. A core that fails before
    /// its first frame can stay open with no end event (mkxp's
    /// `EngineHost::init`), and the player then closes Empo.
    private var errorStoppedTheStart: Bool {
        sessionShowedError && !engineReady
    }

    /// The game waits while this is true. A player who closes Empo then
    /// must not get a crash report on the next launch.
    private var alertHoldsGame: Bool {
        (shownError != nil || infoMessage != nil) && session.openedCore?.waitsForAlerts == true
    }

    /// Runs on `UIApplication.didEnterBackgroundNotification`.
    /// Flushes wall-clock play time for any live session (in-game
    /// or paused-to-library). Metadata then survives a force-quit.
    func flushSessionPlayTimeForBackground() {
        guard activeSessionGame != nil else { return }
        session.recordSessionPlayTime()
        // Same reason as the play time: the user can close Empo from
        // the app switcher, and no callback follows. A save the game
        // wrote before that must still join the set of SPEC 3.6.
        GameSaveWatch.shared.takeReading()
    }

    /// Runs on `UIApplication.didEnterBackgroundNotification`. The
    /// marker says at the next launch that Empo ended in the
    /// background with this game open.
    func writeBackgroundMarker() {
        guard let container = activeSessionGame?.container,
            let state = Self.backgroundSessionState(
                phase: phase, resuming: resumeTask != nil, paused: PauseManager.shared.pausedGame != nil)
        else { return }
        session.writeBackgroundMarker(state: state, for: container)
    }

    func removeBackgroundMarker() {
        guard let container = activeSessionGame?.container else { return }
        session.removeBackgroundMarker(for: container)
    }

    /// `resuming`: `resumePausedGame` already resumed the engine, and
    /// `phase` becomes `.playing` after the zoom animation.
    static func backgroundSessionState(
        phase: GamePhase?, resuming: Bool, paused: Bool
    ) -> BackgroundSession.State? {
        switch phase {
        case .loading: .loading
        case .playing: .playing
        case .ended: nil
        case nil: resuming ? .playing : paused ? .paused : nil
        }
    }

    /// Restarts the session timer after the app returns from the
    /// background. A paused game has no timer.
    func resumeSessionTimingAfterBackground() {
        guard PauseManager.shared.pausedGame == nil else { return }
        session.resumeSessionTiming(for: selectedGame)
    }
}

// MARK: - Missing game core

extension AppState {
    /// The core the game needs, when this build does not carry it, and
    /// nil when it does. `GameLibraryView` refuses the tap.
    ///
    /// Import refuses such a game too, so this covers a library the user
    /// filled with a build that had more cores.
    static func missingCore(for container: GameContainer) -> (any GameCore)? {
        guard let core = GameCores.core(forGameAt: container.gameURL), !core.isInThisBuild else {
            return nil
        }
        return core
    }
}

extension AppState: EngineSessionCoordinatorDelegate {
    // A resumed game already runs, and `phase` follows after the zoom.
    var coordinatorPhase: GamePhase? { resumeTask != nil ? .playing : phase }
    var coordinatorEngineReady: Bool { engineReady }
    var coordinatorSelectedGame: GameEntry? { selectedGame }
    var coordinatorActiveSessionGame: GameEntry? { activeSessionGame }

    func coordinatorFrameRendered() {
        if phase == .loading, !engineReady {
            Haptics.success()
            engineReady = true
            restoreCrashMarker()
        } else if coordinatorPhase == .playing {
            PauseManager.shared.snapshotCanFade = true
        }
    }

    func coordinatorEngineTerminatedUnexpectedly(cleanExit: Bool, reportedInBackground: Bool) {
        // We intentionally do NOT set phase = nil here. If phase
        // becomes nil while an error alert already presents, SwiftUI
        // swallows the NavigationStack pop.
        if !cleanExit, !sessionShowedError, !reportedInBackground {
            ErrorReports.gameCrash(
                game: reportedGame, saveLoad: saveLoad, end: .game, detail: session.crashDetail)
        }
        phase = .ended(clean: cleanExit, started: coordinatorPhase == .playing)
        clearEndedGame()
    }

    private func clearEndedGame() {
        // The backup backbone of SPEC 7.3 runs at session end. The
        // game goes away below, so read it first.
        let played = activeSessionGame
        quitOnPause = false
        EngineState.shared.pauseRequest = nil
        quitTask?.cancel()
        quitTask = nil
        resumeTask?.cancel()
        resumeTask = nil
        selectedGame = nil
        launchedSettings = nil
        // Unbind the controls layout. Library-screen UI that reads
        // it then sees a neutral default, and mutations (they should
        // not occur, but still) do not write to the last-played
        // game's slot. `switchGame(nil)` also flushes any pending
        // edits.
        ControlsLayout.shared.switchGame(id: nil, container: nil)
        ControlsLayout.shared.screenRegion.endSession()
        engineReady = false
        PauseManager.shared.reset()
        // Last, because 7.6 counts a paused session as live and
        // `reset()` is what ends it.
        BackupScheduler.shared.playSessionDidEnd(game: played)
    }

    func coordinatorPausedGameStopped() {
        killPausedGame()
    }

    func coordinatorGameEndedInBackground(_ session: BackgroundSession) {
        ErrorReports.backgroundEnd(session, endedProcess: .game, game: reportedGame)
    }

    func coordinatorGameRectDidChange(_ rect: CGRect) {
        let engineState = EngineState.shared
        if engineState.gameRect != rect {
            engineState.gameRect = rect
        }
    }

    private var reportedGame: ErrorReports.Game? {
        GameReport.last.map { ($0.gameTitle, $0.logURL) }
    }

    func coordinatorDidReportEngineError(_ message: String) {
        session.note("Error shown: \(message)")
        sessionShowedError = true
        ErrorReports.gameError(message, game: reportedGame, saveLoad: saveLoad)
        shownError = ShownError(message: message)
        if alertHoldsGame { clearCrashMarker() }
    }

    func coordinatorDidReportEngineInfo(_ message: String) {
        session.note("Message shown: \(message)")
        ErrorReports.gameMessage(message, game: reportedGame, saveLoad: saveLoad)
        infoMessage = GameMessage(text: message)
        if alertHoldsGame { clearCrashMarker() }
    }

    func coordinatorSaveLoaded() {
        saveLoad = .at(.now)
    }

    func coordinatorDidRepairSave(_ detail: String) {
        session.note("The engine repaired a save: \(detail)")
        ErrorReports.saveRepaired(detail, game: reportedGame, saveLoad: saveLoad)
    }

    func coordinatorWindowsFunctionMissing(_ name: String) {
        ErrorReports.windowsFunctionMissing(name, game: reportedGame)
    }

    func coordinatorGameRestarted(atTitle: Bool, stop: String) {
        session.note(
            "The game started again \(atTitle ? "at its title screen" : "at its resume point"): \(stop)")
        ErrorReports.gameRestarted(atTitle: atTitle, stop: stop, game: reportedGame)
        infoMessage = GameMessage(text: getGameRestartMessage(atTitle: atTitle))
    }

    func coordinatorEngineDidPause(snapshot: UIImage?) {
        handlePause(snapshot: snapshot)
    }
}
