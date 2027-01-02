import Foundation
import GameProbe

/// What the Backup sheet of SPEC 13.15 reads and writes for one
/// game.
///
/// The status line comes from `GameBackupStatusRules` and the locks
/// come from `BackupSheetLockRules`, both inside GameProbe. This
/// file reads the files, the targets, and the state store those
/// rules take as inputs.
@MainActor
@Observable
final class BackupSheetModel {

    let container: GameContainer
    let gameName: String

    private(set) var status = GameBackupStatus(state: .notSetUp)
    private(set) var lastSuccessAt: Date?
    /// Read live, so a pause from this sheet flips "Pause" back to
    /// "Back up now" while the sheet stays open.
    var locks: BackupSheetLocks {
        BackupSheetLockRules.locks(
            runInFlight: BackupRunMonitor.shared.runningGameKeys.contains(gameKey),
            openGameName: EngineSessionCoordinator.shared.openGameName,
            hold: hold)
    }
    private var hold: BackupSheetHold?
    private(set) var mode: BackupMode?
    /// What each mode would upload for this game, per 5.14.
    private(set) var fullBytes: Int64 = 0
    private(set) var slimBytes: Int64 = 0
    /// What this game holds on every target together.
    private(set) var storedBytes: Int64 = 0
    /// `nil` until the files are read. An edit made on an empty
    /// editor would save an empty mark list over the user's marks.
    private(set) var editor: SaveFileEditorModel?
    /// The game's backup settings are damaged. A new mode choice writes a
    /// new file, and the editor opens again.
    private(set) var settingsUnread = false
    private(set) var leftovers = GameLeftovers()
    private(set) var hasATarget = false
    /// The first oversized write this game still owes an answer.
    private(set) var pendingAsk: PendingWriteAsk?

    var gameKey: String { BackupKeys.gameKey(containerFolderName: container.folderName) }

    /// The line the "Backup" value row of 13.15 shows, so the row
    /// and the sheet always say the same thing.
    var line: String {
        status.line(lastSuccessText: lastSuccessAt.map(BackupText.day))
    }

    init(container: GameContainer, gameName: String) {
        self.container = container
        self.gameName = gameName
    }

    // MARK: - Reading

    /// Everything the sheet shows. The sheet reads this once, on
    /// the way in.
    func load() async {
        refresh()
        reads += 1
        let read = reads
        // The files of a large game take a while, and "Back up now" must not
        // wait for them.
        let hold = await readTheHold()
        // A later read started meanwhile and saw a newer mode.
        guard read == reads else { return }
        self.hold = hold
        await readTheFiles()
    }

    private var reads = 0

    private func readTheHold() async -> BackupSheetHold? {
        guard await Self.hasAnOpenLocation() else { return .noLocation }
        let resolution = try? await GameBackupSets.resolveMode(
            for: container, targets: BackupTargets.thresholds())
        guard case .ask = resolution else { return nil }
        return .modeNotChosen
    }

    private static func hasAnOpenLocation() async -> Bool {
        for target in BackupTargets.writable() where !target.isPlaceholder {
            if await BackupTargets.provider(for: target) != nil { return true }
        }
        return false
    }

    /// What a run, a lock, or a target changes. It opens the state
    /// database once and walks no directory.
    func refresh() {
        let descriptors = BackupTargets.load()
        hasATarget = !descriptors.isEmpty
        mode = (try? GameBackupIntent.load(from: container.empoStateURL))?.mode

        let store = try? BackupRoot.openStateStore()
        defer { store?.close() }
        readTheStatus(descriptors, store: store)
        readTheStore(descriptors, store: store)
        pendingAsk = GameSaveWatch.shared.pendingAsks(forGame: container.id).first.map {
            PendingWriteAsk(path: $0, sizeBytes: Self.size(of: $0, in: container))
        }
    }

    /// What a change to the game's own files changes. It resolves
    /// the backup set twice and walks the container, so only a
    /// write that moves a file asks for it.
    ///
    /// Both modes resolve, because the picker names both sizes
    /// whichever mode the game is in.
    private func readTheFiles() async {
        let read = reads
        let marks: [String]?
        do {
            marks = try GameBackupIntent.load(from: container.empoStateURL).manualMarks
        } catch {
            // No editor, so a save from it cannot replace the marks
            // that the damaged file still holds.
            BackupLog.line("BackupSheetModel", "The backup settings did not read: \(error)")
            marks = nil
        }
        // A new mode choice over a damaged file starts with no marks, so
        // the sizes count none.
        let full = await resolve(.full, marks: marks ?? [])
        let slim = await resolve(.slim, marks: marks ?? [])
        let leftovers = await Self.leftovers(inside: container.url)
        // A game can have thousands of save files.
        let editor = await Task.detached {
            marks.map { SaveFileEditorModel.from(slim, manualMarks: $0) }
        }.value
        // A later read started meanwhile and holds newer marks.
        guard read == reads else { return }
        fullBytes = full.totalSize
        slimBytes = slim.totalSize
        self.editor = editor
        settingsUnread = marks == nil
        self.leftovers = leftovers
    }

    private func readTheStatus(_ descriptors: [TargetDescriptor], store: BackupStateStore?) {
        let read = GameBackupStatusReader.read(
            gameKey: gameKey,
            lastPlayedAt: GameMetadata.load(from: container).lastPlayed,
            descriptors: descriptors,
            store: store,
            now: Date())
        status = read.status
        lastSuccessAt = read.lastSuccessAt
    }

    private func resolve(_ mode: BackupMode, marks: [String]) async -> GameBackupSet {
        let request = await GameBackupSets.request(for: container, mode: mode, manualMarks: marks)
        return await Task.detached { BackupSetResolver.resolve(request) }.value
    }

    private func readTheStore(_ descriptors: [TargetDescriptor], store: BackupStateStore?) {
        guard let store else { return }
        storedBytes = descriptors.reduce(0) { total, descriptor in
            total + ((try? store.storedBytes(targetId: descriptor.id, gameKey: gameKey)) ?? 0)
        }
    }

    // MARK: - Writing

    /// Answering here satisfies the ask of 3.5, so the sheet never
    /// fires it.
    func setMode(_ mode: BackupMode) async {
        do {
            if try GameBackupSets.setMode(mode, for: container) {
                BackupScheduler.shared.markDirty(container: container)
            }
        } catch {
            BackupLog.line("BackupSheetModel", "The backup mode was not saved: \(error)")
        }
        await load()
    }

    func setMarks(_ editor: SaveFileEditorModel) async {
        do {
            let intent = try GameBackupIntent.load(from: container.empoStateURL)
            try editor.applied(to: intent).save(to: container.empoStateURL)
        } catch {
            BackupLog.line("BackupSheetModel", "The save file marks were not saved: \(error)")
        }
        await load()
    }

    /// "Back up now" for one game, per 13.11.
    func backUpNow() {
        BackupScheduler.shared.pressBackUpNow(.game(gameKey: gameKey, gameName: gameName))
    }

    func pause() {
        BackupScheduler.shared.pauseTheRun()
    }

    // MARK: - The oversized write of 3.6

    func answerTheAsk(path: String, joins: Bool) async {
        if joins {
            GameSaveWatch.shared.acceptAsk(path: path, forGame: container.id)
        } else {
            GameSaveWatch.shared.declineAsk(path: path, container: container)
        }
        await load()
    }

    private static func size(of path: String, in container: GameContainer) -> Int64 {
        let url = container.url.appendingPathComponent(path)
        return Int64((try? url.resourceValues(forKeys: [.fileSizeKey]))?.fileSize ?? 0)
    }

    // MARK: - The restore door of 11.3

    /// This game's snapshots on every target and every namespace,
    /// newest first.
    /// It throws only when no location answered, so one location
    /// that is down does not hide the backups on the others.
    func snapshots() async throws -> [SnapshotRow] {
        let marker = await GameIdentities.versionMarker(for: container)
        try Task.checkCancellation()
        var rows: [SnapshotRow] = []
        var failure: Error?
        for descriptor in BackupTargets.load() {
            guard let provider = await BackupTargets.provider(for: descriptor) else { continue }
            let scan = RestoreScan(provider: provider, descriptor: descriptor)
            do {
                rows += try await scan.rows(of: .game(key: gameKey), localMarker: marker)
            } catch {
                failure = error
            }
        }
        if rows.isEmpty, let failure { throw failure }
        return RestorePicker.newestFirst(rows)
    }

    func restore(
        _ row: SnapshotRow, scope: RestoreScope, replacesTheTree: Bool
    ) async -> RestoreOutcome {
        guard let descriptor = BackupTargets.load().first(where: { $0.id == row.targetId }),
            let provider = await BackupTargets.provider(for: descriptor)
        else { return .failed(String(localized: "This location isn't set up on this device any more.")) }
        let outcome = await RestoreCoordinator.shared.restore(
            row, into: container, provider: provider, descriptor: descriptor,
            scope: scope, replacesTheTree: replacesTheTree)
        await load()
        return outcome
    }

    // MARK: - The leftovers of 11.12

    func deleteTheTrees() async {
        leftovers = await Self.leftovers(inside: container.url, deleting: leftovers.trees)
    }

    func deleteTheFiles() async {
        leftovers = await Self.leftovers(inside: container.url, deleting: leftovers.files)
    }

    /// Deletes `urls`, then walks the container again. A replaced game
    /// folder can hold gigabytes, so both run off the main actor.
    nonisolated private static func leftovers(
        inside container: URL, deleting urls: [URL] = []
    ) async -> GameLeftovers {
        for url in urls {
            try? FileManager.default.removeItem(at: url)
        }
        return RestoreLeftovers.inside(container)
    }
}
