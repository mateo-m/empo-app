import Foundation
import GameProbe
import UIKit

@MainActor
protocol BackupRunning: AnyObject {
    func runBackup(
        scope: BackupScanScope, trigger: BackupTrigger, progress: Progress?
    ) async -> BackupPassResult
}

struct BackupPassResult: Sendable {
    var didFinish: Bool
    var targets: [BackupPassTarget]

    init(didFinish: Bool = false, targets: [BackupPassTarget] = []) {
        self.didFinish = didFinish
        self.targets = targets
    }
}

/// One target as a pass left it. A target with no cause re-arms its
/// notifications, per 7.11, so a clean target still belongs here.
struct BackupPassTarget: Sendable {
    var id: String
    var label: String
    var causes: Set<BackupFailFastCause>

    init(id: String, label: String, causes: Set<BackupFailFastCause> = []) {
        self.id = id
        self.label = label
        self.causes = causes
    }
}

/// The one place that decides when a backup run starts, per SPEC 7.
///
/// The rules it applies are pure and live in GameProbe. This file
/// holds what only iOS answers: the app lifetime, the background
/// grant, the device conditions, and the two background tasks.
@MainActor
final class BackupScheduler {

    static let shared = BackupScheduler()

    private init() {}

    var runner: any BackupRunning = BackupPass.shared

    /// The network cause the stale line carries, per 7.4. It is
    /// `waitingForWiFi` while the switch is off and the device is on
    /// cellular.
    private(set) var networkCause: StaleCause?

    /// The written detail of a run the process did not survive.
    static let interruptedDetail = String(localized: "the run stopped when Empo closed")

    private var didStart = false
    private var foregroundWait: Task<Void, Never>?
    /// The pass in flight, whatever started it, so that Pause stops it.
    /// `BackupRunMonitor.isRunning` is true for the same span.
    private var inFlight: Task<BackupPassResult, Never>?
    /// Counts the presses of Pause. A press that waits for the pass in
    /// flight drops when Pause comes during its wait.
    private var pauses = 0
    private var holds = 0
    private var runAskedDuringHold = false
    private(set) var runAfterHold: Task<Void, Never>?
    private var openedStore: BackupStateStore?
    /// A failed open tries again at the next use.
    private var store: BackupStateStore? {
        if openedStore == nil { openedStore = try? BackupRoot.openStateStore() }
        return openedStore
    }

    // MARK: - Launch

    func start() {
        guard !didStart else { return }
        didStart = true

        BackupRoot.prepare()
        BackupNetwork.start()
        BackupTransferSession.shared.start()
        ICloudDriveGate.shared.start()
        BackupTaskScheduler.scheduleNightly()
        PackageRecord.deleteThePackagesWithoutARecord(localRoot: BackupRoot.layout.root)
        BackupLog.debug("BackupScheduler", "the schedule started")
        // The active notification of this launch fires before the
        // gate opens, so the catch-up wait starts by hand here.
        BackupLaunchGate.shared.whenOpen {
            self.observeAppLifetime()
            self.appDidBecomeActive()
            self.countTheRunsThatVanished()
            self.saveTheMissingManifestSizes()
        }
    }

    private func saveTheMissingManifestSizes() {
        guard let store = try? BackupRoot.openStateStore() else { return }
        Task.detached(priority: .utility) {
            defer { store.close() }
            do {
                try store.saveMissingManifestSizes()
            } catch {
                BackupLog.line("BackupScheduler", "The manifest sizes were not saved: \(error)")
            }
        }
    }

    private func observeAppLifetime() {
        let center = NotificationCenter.default
        center.addObserver(
            forName: UIApplication.didEnterBackgroundNotification,
            object: nil, queue: .main
        ) { _ in
            MainActor.assumeIsolated { BackupScheduler.shared.appDidEnterBackground() }
        }
        center.addObserver(
            forName: UIApplication.didBecomeActiveNotification,
            object: nil, queue: .main
        ) { _ in
            MainActor.assumeIsolated { BackupScheduler.shared.appDidBecomeActive() }
        }
        for name in [ProcessInfo.thermalStateDidChangeNotification, .NSProcessInfoPowerStateDidChange] {
            center.addObserver(forName: name, object: nil, queue: .main) { _ in
                MainActor.assumeIsolated { BackupScheduler.shared.conditionsDidChange() }
            }
        }
    }

    /// A pause of 7.5 ends when its condition ends, not at the next
    /// trigger.
    func conditionsDidChange() {
        guard let pause = BackupRunMonitor.shared.pause, !BackupRunMonitor.shared.isRunning else {
            return
        }
        switch pause {
        case .gameRunning:
            return
        case .restoreRunning:
            guard !RestoreCoordinator.shared.isRestoring else { return }
        case .heat:
            guard ResourcePolicy.resumesStagingAfterHeat(BackupDeviceConditions.thermalState) else {
                return
            }
        case .lowPowerMode:
            guard !ProcessInfo.processInfo.isLowPowerModeEnabled else { return }
        }
        BackupLog.debug("BackupScheduler", "the pause ended, \(pause.line) no more")
        Task { await run(trigger: .foreground) }
    }

    // MARK: - The backbone

    /// Runs the backbone pass as the app goes to the background.
    ///
    /// A live session stops it, per 7.6. A background pause keeps the
    /// player view mounted, so a paused session still counts as live
    /// and backgrounding during play is not session end.
    private func appDidEnterBackground() {
        foregroundWait?.cancel()
        foregroundWait = nil
        guard !BackupDeviceConditions.isSessionLive else { return }
        Task { await runUnderTheGrant(.sessionEndOrBackground) }
    }

    /// The other half of the backbone. `AppState` calls it once the
    /// engine terminates and the session is over.
    func playSessionDidEnd(game: GameEntry?) {
        if let container = game?.container {
            markDirty(container: container)
        }
        Task { await runUnderTheGrant(.sessionEndOrBackground) }
    }

    /// Marks a game for the next backbone pass, which scans dirty
    /// games alone.
    func markDirty(container: GameContainer) {
        let gameKey = BackupKeys.gameKey(containerFolderName: container.folderName)
        do {
            try store?.markDirty(
                gameKey: gameKey, targetIds: BackupTargets.load().map(\.id), at: Date())
        } catch {
            // The next foreground pass scans the whole library, so the
            // game still goes up then.
            BackupLog.line("BackupScheduler", "\(gameKey) was not marked for backup: \(error)")
        }
    }

    private func runUnderTheGrant(_ trigger: BackupTrigger) async {
        await BackupBackgroundTask.run(named: "backup.\(trigger.rawValue)") {
            await BackupScheduler.shared.run(trigger: trigger)
        }
    }

    // MARK: - The catch-up pass

    /// Starts the 30-second wait of 7.3. Launching Empo and tapping
    /// into a game scans nothing, because the wait never ends.
    private func appDidBecomeActive() {
        guard foregroundWait == nil, !BackupDeviceConditions.isSessionLive else { return }
        foregroundWait = Task { [weak self] in
            try? await Task.sleep(for: .seconds(BackupTriggerPlan.foregroundDelay))
            guard !Task.isCancelled else { return }
            self?.foregroundWait = nil
            await self?.run(trigger: .foreground)
        }
    }

    // MARK: - The manual button

    /// "Back up now", from the Backup sheet of one game or from the
    /// Backups screen. There is no third entry point, per 13.11.
    ///
    /// `overCellular` lets this one run use cellular, per 7.4. It
    /// never changes the stored switch.
    func pressBackUpNow(_ press: ManualBackupPress, overCellular: Bool = false) {
        // Low Data Mode holds every upload and has no bypass, per
        // 7.4. A continued-processing task would show "Starting" for
        // as long as the hold lasts, so the pass runs without one.
        if BackupNetwork.isConstrained {
            BackupLog.debug("BackupScheduler", "manual press in Low Data Mode, the pass runs without a task")
            runManualWithoutTask(press, overCellular: overCellular)
            return
        }
        guard !BackupTaskScheduler.submitManual(press, overCellular: overCellular) else { return }
        // The system refused the task, or has none before iOS 26, so
        // the pass runs in the foreground and hands its uploads to the
        // background session.
        runManualWithoutTask(press, overCellular: overCellular)
    }

    private func runManualWithoutTask(_ press: ManualBackupPress, overCellular: Bool) {
        if #available(iOS 26.0, *) {
            startManualRun(press, overCellular: overCellular)
            return
        }
        // Before iOS 26, the short extra time after the user leaves
        // the app is the only time the pass gets in the background.
        Task {
            await BackupBackgroundTask.run(named: "backup.manual") {
                await BackupScheduler.shared.run(trigger: .manual, press: press, overCellular: overCellular)
            }
        }
    }

    /// Every manual pass starts here, under the system task or
    /// without one. The task ends when the pass of this press ends.
    @discardableResult
    func startManualRun(
        _ press: ManualBackupPress, overCellular: Bool = false, progress: Progress? = nil
    ) -> Task<Void, Never> {
        Task {
            _ = await run(
                trigger: .manual, press: press, overCellular: overCellular, progress: progress)
        }
    }

    /// Pause, from the run block of 13.4 or the Backup sheet of
    /// 13.15.
    ///
    /// The engine reads `Task.isCancelled` at every file boundary,
    /// per 7.6, so a cancel leaves whole files behind and the
    /// checkpoint of 6.5 carries the rest to the next run. The
    /// upload in flight is cancelled too, per 7.5.
    func pauseTheRun() {
        BackupLog.debug("BackupScheduler", "the user paused the run")
        pauses += 1
        inFlight?.cancel()
        Task { await BackupTransferSession.shared.cancelEveryTransfer() }
    }

    /// Stops the pass in flight and starts no pass until `body` ends.
    /// A pass it refused runs after that, and so does the pass it
    /// stopped unless `restartsThePass` is false.
    func withRunsHeld<T>(restartsThePass: Bool = true, _ body: () async -> T) async -> T {
        holds += 1
        if let pass = inFlight {
            pauseTheRun()
            _ = await pass.value
            if restartsThePass { runAskedDuringHold = true }
        }
        let result = await body()
        holds -= 1
        if holds == 0, runAskedDuringHold {
            runAskedDuringHold = false
            runAfterHold = Task { await run(trigger: .foreground) }
        }
        return result
    }

    // MARK: - The resume question of 6.5 and 13.18

    func pendingResume() -> BackupIntentRecord? {
        guard let store else { return nil }
        do {
            let record = try store.intent(kind: .interruptedRun)
            return BackupResumeQuestion.asks(record) ? record : nil
        } catch {
            BackupLog.line("BackupScheduler", "The resume record was not read: \(error)")
            return nil
        }
    }

    /// Marked when the sheet shows. A kill with the sheet open runs no
    /// `onDisappear`, so marking on the answer let the same
    /// interruption ask at the next launch too.
    func markResumeAsked() {
        do {
            try store?.markIntentAsked(kind: .interruptedRun)
        } catch {
            BackupLog.line("BackupScheduler", "The resume ask was not marked: \(error)")
        }
    }

    /// The answer takes the record the sheet showed. A run that ends
    /// while the sheet is open clears the stored one.
    func answerResume(
        _ action: BackupResumeQuestion.Action, record: BackupIntentRecord, gameName: String
    ) {
        let effect = BackupResumeQuestion.effect(of: action)
        if effect.startsRunNow {
            pressBackUpNow(
                record.gameKey.map { .game(gameKey: $0, gameName: gameName) } ?? .library)
        }
        guard !effect.keepsRecord else { return }
        // The catch-up run of 7.3 can start with the sheet open, and
        // it reads the staged files.
        Task {
            await withRunsHeld(restartsThePass: false) {
                do {
                    try store?.clearIntent(kind: .interruptedRun)
                    if effect.cleansStagingAndOutbox { Self.cleanStagingAndOutbox() }
                } catch {
                    BackupLog.line("BackupScheduler", "The resume answer was not applied: \(error)")
                }
            }
        }
    }

    /// Stop backup throws the staged copies and the outbox away. The
    /// blobs the target already confirmed stay where they are,
    /// because the store is content addressed.
    private static func cleanStagingAndOutbox() {
        let fm = FileManager.default
        for directory in [BackupRoot.layout.staging, BackupRoot.layout.outbox] {
            for name in (try? fm.contentsOfDirectory(atPath: directory.path)) ?? [] {
                try? fm.removeItem(at: directory.appendingPathComponent(name))
            }
        }
    }

    // MARK: - One pass

    /// Applies the gates of 7.4, 7.5, and 7.6, then hands the pass to
    /// the runner.
    @discardableResult
    func run(
        trigger: BackupTrigger,
        press: ManualBackupPress? = nil,
        overCellular: Bool = false,
        progress: Progress? = nil
    ) async -> Bool {
        // A press that comes while a pass runs waits for it, then gets
        // its own pass. Its system task and its cellular grant stay
        // with it.
        while let current = inFlight {
            guard press != nil else {
                close(progress)
                return false
            }
            let pausesBefore = pauses
            _ = await current.value
            guard pauses == pausesBefore else {
                close(progress)
                return false
            }
        }

        guard holds == 0 else {
            runAskedDuringHold = true
            close(progress)
            return false
        }

        let conditions = BackupDeviceConditions.now(isManual: trigger == .manual)
        switch ResourcePolicy.stagingGate(conditions) {
        case .pause(let reason):
            BackupRunMonitor.shared.pause = reason
            BackupLog.debug("BackupScheduler", "\(trigger.rawValue) paused: \(reason.line)")
            close(progress)
            return false
        case .run:
            BackupRunMonitor.shared.pause = nil
        }

        guard didStart else {
            BackupLog.debug("BackupScheduler", "\(trigger.rawValue) came before the start")
            close(progress)
            return false
        }

        BackupNetwork.allowsThisRunOverCellular = overCellular
        // The uploads wait inside the transfer daemon, and the stale
        // line says what they wait for. Staging still runs, because
        // the clock of 7.1 runs while Empo's own policy blocks the
        // run.
        networkCause = ResourcePolicy.blockedCause(
            policy: BackupNetwork.policy, isOnCellular: BackupNetwork.isOnCellular)

        BackupLog.debug(
            "BackupScheduler",
            "\(trigger.rawValue) runs, network \(networkCause == nil ? "clear" : BackupNetwork.waitingLine)")

        BackupRunMonitor.shared.runBegins()
        progress?.totalUnitCount = 1

        let pass = Task {
            defer {
                BackupNetwork.allowsThisRunOverCellular = false
                BackupRunMonitor.shared.runEnds(cancelled: Task.isCancelled)
                inFlight = nil
            }
            return await runner.runBackup(
                scope: BackupTriggerPlan.scope(of: trigger, press: press),
                trigger: trigger,
                progress: progress)
        }
        inFlight = pass
        // The system cancels the task of a background grant when the
        // grant expires, and that cancel must reach the pass too.
        let result = await withTaskCancellationHandler {
            await pass.value
        } onCancel: {
            pass.cancel()
        }

        close(progress)
        record(result.didFinish ? .succeeded : .otherFailure)
        report(result.targets)
        return result.didFinish
    }

    /// A continued-processing task that stops reporting progress is
    /// expired by the system, so every exit closes it.
    private func close(_ progress: Progress?) {
        guard let progress else { return }
        progress.totalUnitCount = max(progress.totalUnitCount, 1)
        progress.completedUnitCount = progress.totalUnitCount
    }

    // MARK: - Force quit

    /// Counts the runs that vanished with the process, per 7.10.
    ///
    /// Empo cannot see a force quit. What it sees at launch is a run
    /// row that never finished while the background session carries
    /// no task for it. The foreground pass then restarts the work.
    private func countTheRunsThatVanished() {
        Task { [weak self] in
            // The daemon still carries the run, so the process death
            // cost nothing.
            guard await !BackupTransferSession.shared.holdsALiveUpload() else { return }
            self?.closeTheRunsThatVanished()
        }
    }

    private func closeTheRunsThatVanished() {
        guard let store else { return }
        do {
            let open = try store.runHistory().filter { $0.end == nil }
            guard !open.isEmpty else { return }

            // One launch counts one interrupted run, however many
            // targets the run covered.
            record(.interrupted)

            // The process died at an unknown time after the start.
            for var row in open {
                row.end = BackupRunEnd(
                    outcome: .failed, finishedAt: row.startedAt, detail: Self.interruptedDetail)
                try store.recordRun(row)
            }
        } catch {
            BackupLog.line("BackupScheduler", "The vanished runs were not closed: \(error)")
        }
    }

    private func record(_ ending: InterruptedRunEnding) {
        guard let store else { return }
        do {
            try store.saveInterruptedRunTally(store.interruptedRunTally().recording(ending))
        } catch {
            BackupLog.line("BackupScheduler", "The interrupted run tally was not saved: \(error)")
        }
    }

    // MARK: - The three notifications

    /// Reports every target the pass touched, per 7.11. A target with
    /// no cause re-arms, so a clean target must come through here.
    private func report(_ targets: [BackupPassTarget]) {
        guard let store else { return }
        BackupNotifier.report(targets, store: store)
    }
}
