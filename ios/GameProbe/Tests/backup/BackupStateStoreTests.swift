import CSQLite
import Foundation
import XCTest

@testable import GameProbe

/// The local cache of SPEC 6.2, 6.3, 6.5, and 6.6.
final class BackupStateStoreTests: XCTestCase {

    private var tempRoot: URL!
    private let now = Date(timeIntervalSince1970: 1_777_593_600)  // 2026-05-01T00:00:00Z
    private let targetId = "target-icloud"
    private let namespaceId = "3f2b9c1d4e5a6b7c8d9e0f1a2b3c4d5e"

    override func setUpWithError() throws {
        try super.setUpWithError()
        tempRoot = FileManager.default.temporaryDirectory
            .appendingPathComponent("BackupStateStoreTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: tempRoot, withIntermediateDirectories: true)
    }

    override func tearDown() {
        try? FileManager.default.removeItem(at: tempRoot)
        super.tearDown()
    }

    private var databaseURL: URL {
        tempRoot.appendingPathComponent("state.sqlite")
    }

    private func makeStore() throws -> BackupStateStore {
        try BackupStateStore(url: nil)
    }

    private func manifest(
        containerFolderName: String = "Yume Nikki", hashes: [String]
    ) -> SnapshotManifest {
        SnapshotManifest(
            mode: .slim,
            containerFolderName: containerFolderName,
            entries: hashes.enumerated().map { index, hash in
                SnapshotManifest.Entry(
                    root: .container,
                    path: "Game/Save\(index).rvdata2",
                    size: 2048,
                    modifiedAt: now,
                    hash: hash,
                    compression: .zlib)
            })
    }

    private func hash(_ seed: String) -> String {
        ContentHash.hex(ofUTF8: seed)
    }

    // MARK: - Open, migrate, and rebuild, per 6.3

    func testAFreshDatabaseOpensUsableAndAsksForARebuild() throws {
        let store = try BackupStateStore(url: databaseURL)
        defer { store.close() }

        XCTAssertEqual(store.openOutcome, .created)
        XCTAssertTrue(store.needsRebuildFromTarget)
        try store.markDirty(gameKey: "abc", targetIds: [targetId], at: now)
        XCTAssertEqual(try store.dirtyGames().count, 1)
    }

    func testReopeningTheSameSchemaKeepsTheRowsAndNeedsNoRebuild() throws {
        let first = try BackupStateStore(url: databaseURL)
        try first.markDirty(gameKey: "abc", targetIds: [targetId], at: now)
        first.close()

        let second = try BackupStateStore(url: databaseURL)
        defer { second.close() }

        XCTAssertEqual(second.openOutcome, .opened)
        XCTAssertFalse(second.needsRebuildFromTarget)
        XCTAssertEqual(try second.dirtyGames().map(\.gameKey), ["abc"])
    }

    func testAnOlderSchemaVersionRebuildsAndStaysUsable() throws {
        let first = try BackupStateStore(url: databaseURL)
        try first.markDirty(gameKey: "abc", targetIds: [targetId], at: now)
        first.close()

        // Version 5 migrates, so the oldest version without a
        // migration is 4.
        let raw = try SQLiteDatabase(url: databaseURL)
        try raw.setUserVersion(4)
        raw.close()

        let store = try BackupStateStore(url: databaseURL)
        defer { store.close() }

        XCTAssertEqual(store.openOutcome, .rebuilt(.schemaVersion(found: 4)))
        XCTAssertTrue(store.needsRebuildFromTarget)
        XCTAssertEqual(try store.dirtyGames(), [])
        try store.markDirty(gameKey: "def", targetIds: [targetId], at: now)
        XCTAssertEqual(try store.dirtyGames().map(\.gameKey), ["def"])
    }

    func testVersion5KeepsEachDirtyMarkForEveryTargetItKnows() throws {
        let raw = try SQLiteDatabase(url: databaseURL)
        try raw.execute(Self.version5Schema)
        try raw.execute(
            """
            INSERT INTO target_status (targetId) VALUES ('target-a');
            INSERT INTO staleness (targetId, gameKey) VALUES ('target-b', 'other');
            INSERT INTO staleness (targetId, gameKey, lastSuccessAt, lastAttemptAt)
                VALUES ('target-a', 'abc', 500, 600);
            INSERT INTO dirty_game (gameKey, markedAt, reason) VALUES ('abc', 1000, 'play session');
            INSERT INTO intent_record (
                kind, targetId, gameKey, snapshotId, uploadedBytes, remainingBytes,
                restoreScope, replacesTree, createdAt, asked)
            VALUES ('interrupted-restore', 'target-a', 'abc', 'snap', 0, 0, 'whole-game', 1, 1000, 0);
            INSERT INTO run_record VALUES ('open', 'target-a', 900, NULL, 'failed', 0, 0, 'closed early');
            INSERT INTO run_record VALUES ('done', 'target-a', 800, 860, 'partial', 10, 2, NULL);
            INSERT INTO pending_deletion VALUES ('target-a', 'gone', 700, '["bucket"]');
            INSERT INTO scheduler_state VALUES (
                'notification-ledger',
                'device-storage-low' || char(10) || 'sign-in-dead@target-a' || char(10)
                    || 'target-blocked@removed');
            """)
        try raw.setUserVersion(5)
        raw.close()

        let store = try BackupStateStore(url: databaseURL)
        defer { store.close() }

        XCTAssertEqual(store.openOutcome, .opened)
        XCTAssertEqual(
            try store.dirtyGames(),
            [
                DirtyMark(
                    targetId: "target-a", gameKey: "abc",
                    markedAt: Date(timeIntervalSince1970: 1000)),
                DirtyMark(
                    targetId: "target-b", gameKey: "abc",
                    markedAt: Date(timeIntervalSince1970: 1000)),
            ])
        XCTAssertEqual(
            try store.intent(kind: .interruptedRestore)?.work,
            .restore(.replaceTheTree, movedAsideTree: nil))
        XCTAssertEqual(
            try store.runHistory(),
            [
                BackupRunRecord(
                    id: "open", targetId: "target-a", startedAt: Date(timeIntervalSince1970: 900)),
                BackupRunRecord(
                    id: "done", targetId: "target-a", startedAt: Date(timeIntervalSince1970: 800),
                    end: BackupRunEnd(outcome: .partial, finishedAt: Date(timeIntervalSince1970: 860)),
                    uploadedBytes: 10, gameCount: 2),
            ])
        XCTAssertEqual(
            try store.pendingDeletions(targetId: "target-a"),
            [
                PendingDeletion(
                    targetId: "target-a", gameKey: "gone", requestedAt: Date(timeIntervalSince1970: 700))
            ])
        XCTAssertEqual(
            try store.staleness(targetId: "target-a", gameKey: "abc"),
            StalenessClock(
                targetId: "target-a", gameKey: "abc", lastSuccessAt: Date(timeIntervalSince1970: 500)))
        XCTAssertNil(try store.staleness(targetId: "target-b", gameKey: "other"))
        XCTAssertEqual(
            try store.notificationLedger(),
            BackupNotificationLedger(posted: [
                .init(cause: .deviceStorageLow, targetId: nil),
                .init(cause: .signInDead, targetId: "target-a"),
            ]))
        let reopened = try BackupStateStore(url: databaseURL)
        defer { reopened.close() }
        XCTAssertEqual(reopened.openOutcome, .opened)
    }

    func testAVersion5MarkOnAnIdThatNeverRunsDoesNotKeepTheGameInEveryPass() throws {
        let raw = try SQLiteDatabase(url: databaseURL)
        try raw.execute(Self.version5Schema)
        try raw.execute(
            """
            INSERT INTO target_status (targetId) VALUES ('target-a');
            INSERT INTO target_status (targetId) VALUES ('checked-not-added');
            INSERT INTO dirty_game (gameKey, markedAt, reason) VALUES ('abc', 1000, 'play session');
            INSERT INTO intent_record (
                kind, targetId, gameKey, snapshotId, uploadedBytes, remainingBytes,
                restoreScope, replacesTree, createdAt, asked)
            VALUES (
                'interrupted-restore', '\(PackageSource.targetId(packageId: "pkg"))', 'abc', 'snap',
                0, 0, 'whole-game', 0, 1000, 0);
            """)
        try raw.setUserVersion(5)
        raw.close()

        let store = try BackupStateStore(url: databaseURL)
        defer { store.close() }
        try store.clearDirty(
            targetId: "target-a", gameKey: "abc", markedUpTo: Date(timeIntervalSince1970: 1000))

        XCTAssertEqual(try store.dirtyGames().count, 2)
        XCTAssertEqual(
            BackupTriggerPlan.games(
                in: .dirtyGames, dirty: try store.dirtyGames(), library: ["abc"],
                targetIds: ["target-a"]),
            [])
    }

    /// The schema of version 5, as devices hold it.
    private static let version5Schema = """
        CREATE TABLE IF NOT EXISTS uploaded_manifest (
            targetId TEXT NOT NULL,
            gameKey TEXT NOT NULL,
            snapshotId TEXT NOT NULL,
            manifest BLOB NOT NULL,
            uploadedAt REAL NOT NULL,
            PRIMARY KEY (targetId, gameKey)
        );
        CREATE TABLE IF NOT EXISTS run_checkpoint (
            targetId TEXT NOT NULL,
            gameKey TEXT NOT NULL,
            snapshotId TEXT NOT NULL,
            uploadedBytes INTEGER NOT NULL,
            pendingPaths TEXT NOT NULL,
            confirmedBlobs TEXT NOT NULL,
            updatedAt REAL NOT NULL,
            PRIMARY KEY (targetId, gameKey)
        );
        CREATE TABLE IF NOT EXISTS snapshot_ledger (
            targetId TEXT NOT NULL,
            gameKey TEXT NOT NULL,
            snapshotId TEXT NOT NULL,
            createdAt REAL NOT NULL,
            oneOff INTEGER NOT NULL,
            PRIMARY KEY (targetId, gameKey, snapshotId)
        );
        CREATE TABLE IF NOT EXISTS target_status (
            targetId TEXT NOT NULL PRIMARY KEY,
            failureKind TEXT,
            failureDetail TEXT,
            failedAt REAL,
            quotaUsed INTEGER,
            quotaLimit INTEGER,
            quotaAt REAL
        );
        CREATE TABLE IF NOT EXISTS target_maintenance (
            targetId TEXT NOT NULL PRIMARY KEY,
            lastSweepAt REAL
        );
        CREATE TABLE IF NOT EXISTS dirty_game (
            gameKey TEXT NOT NULL PRIMARY KEY,
            markedAt REAL NOT NULL,
            reason TEXT NOT NULL
        );
        CREATE TABLE IF NOT EXISTS pending_deletion (
            targetId TEXT NOT NULL,
            gameKey TEXT NOT NULL,
            requestedAt REAL NOT NULL,
            rescuedBuckets TEXT NOT NULL,
            PRIMARY KEY (targetId, gameKey)
        );
        CREATE TABLE IF NOT EXISTS staleness (
            targetId TEXT NOT NULL,
            gameKey TEXT NOT NULL,
            lastSuccessAt REAL,
            lastAttemptAt REAL,
            partialSince REAL,
            PRIMARY KEY (targetId, gameKey)
        );
        CREATE TABLE IF NOT EXISTS run_record (
            id TEXT NOT NULL PRIMARY KEY,
            targetId TEXT NOT NULL,
            startedAt REAL NOT NULL,
            finishedAt REAL,
            outcome TEXT NOT NULL,
            uploadedBytes INTEGER NOT NULL,
            gameCount INTEGER NOT NULL,
            detail TEXT
        );
        CREATE TABLE IF NOT EXISTS intent_record (
            kind TEXT NOT NULL PRIMARY KEY,
            targetId TEXT NOT NULL,
            gameKey TEXT,
            snapshotId TEXT,
            uploadedBytes INTEGER NOT NULL,
            remainingBytes INTEGER NOT NULL,
            restoreScope TEXT,
            replacesTree INTEGER NOT NULL,
            createdAt REAL NOT NULL,
            asked INTEGER NOT NULL
        );
        CREATE TABLE IF NOT EXISTS scheduler_state (
            key TEXT NOT NULL PRIMARY KEY,
            value TEXT NOT NULL
        );
        CREATE TABLE IF NOT EXISTS partial_tally (
            targetId TEXT NOT NULL,
            gameKey TEXT NOT NULL,
            path TEXT NOT NULL,
            runs INTEGER NOT NULL,
            PRIMARY KEY (targetId, gameKey, path)
        );
        CREATE INDEX IF NOT EXISTS run_record_startedAt ON run_record (startedAt);
        """

    func testANewerSchemaVersionRebuildsToo() throws {
        // The cache is never truth, per 6.3, so a file from a newer
        // build is dropped rather than read half-understood.
        let first = try BackupStateStore(url: databaseURL)
        first.close()
        let raw = try SQLiteDatabase(url: databaseURL)
        try raw.setUserVersion(BackupStateStore.schemaVersion + 7)
        raw.close()

        let store = try BackupStateStore(url: databaseURL)
        defer { store.close() }

        XCTAssertEqual(
            store.openOutcome,
            .rebuilt(.schemaVersion(found: BackupStateStore.schemaVersion + 7)))
    }

    func testACorruptFileRebuildsAndStaysUsable() throws {
        try Data("this is not a database, it is a photo".utf8).write(to: databaseURL)

        let store = try BackupStateStore(url: databaseURL)
        defer { store.close() }

        XCTAssertEqual(store.openOutcome, .rebuilt(.corrupt))
        XCTAssertTrue(store.needsRebuildFromTarget)
        try store.markDirty(gameKey: "abc", targetIds: [targetId], at: now)
        XCTAssertEqual(try store.dirtyGames().map(\.gameKey), ["abc"])
    }

    func testAnOlderSchemaWithAMissingTableRebuildsAndStaysUsable() throws {
        let raw = try SQLiteDatabase(url: databaseURL)
        try raw.execute(Self.version5Schema)
        try raw.execute("DROP TABLE uploaded_manifest")
        try raw.setUserVersion(5)
        raw.close()

        let store = try BackupStateStore(url: databaseURL)
        defer { store.close() }

        XCTAssertEqual(store.openOutcome, .rebuilt(.corrupt))
        try store.markDirty(gameKey: "abc", targetIds: [targetId], at: now)
        XCTAssertEqual(try store.dirtyGames().map(\.gameKey), ["abc"])
    }

    /// A connection that keeps every other one out until it closes.
    private func lockTheDatabase() throws -> SQLiteDatabase {
        let other = try SQLiteDatabase(url: databaseURL)
        try other.execute("PRAGMA locking_mode = EXCLUSIVE; BEGIN EXCLUSIVE")
        return other
    }

    func testAnOpenWaitsForAnotherConnectionsLock() throws {
        let first = try BackupStateStore(url: databaseURL)
        try first.markDirty(gameKey: "abc", targetIds: [targetId], at: now)
        first.close()
        nonisolated(unsafe) let other = try lockTheDatabase()
        // The open below has to meet the lock, and nothing reports that
        // it waits.
        DispatchQueue.global().asyncAfter(deadline: .now() + 0.3) { other.close() }

        let store = try BackupStateStore(url: databaseURL)
        defer { store.close() }

        XCTAssertEqual(store.openOutcome, .opened)
        XCTAssertEqual(try store.dirtyGames().map(\.gameKey), ["abc"])
    }

    func testALockThatOutlastsTheWaitKeepsTheRecords() throws {
        let first = try BackupStateStore(url: databaseURL)
        try first.markDirty(gameKey: "abc", targetIds: [targetId], at: now)
        first.close()
        let other = try lockTheDatabase()

        XCTAssertThrowsError(try BackupStateStore(url: databaseURL)) { error in
            XCTAssertEqual((error as? SQLiteError)?.code, SQLITE_BUSY)
        }
        other.close()

        let store = try BackupStateStore(url: databaseURL)
        defer { store.close() }
        XCTAssertEqual(store.openOutcome, .opened)
        XCTAssertEqual(try store.dirtyGames().map(\.gameKey), ["abc"])
    }

    func testARebuildKeepsTheRecordsOfAnotherOpenThatRebuiltFirst() throws {
        let first = try BackupStateStore(url: databaseURL)
        try first.markDirty(gameKey: "abc", targetIds: [targetId], at: now)
        try first.database.setUserVersion(4)
        first.close()
        // Unlike `lockTheDatabase`, this lock lets the open read.
        nonisolated(unsafe) let other = try SQLiteDatabase(url: databaseURL)
        try other.execute("BEGIN IMMEDIATE")
        try other.setUserVersion(BackupStateStore.schemaVersion)
        // The open below has to read the old version and then meet the
        // lock, and nothing reports that it waits.
        let commit = DispatchWorkItem { try? other.execute("COMMIT") }
        DispatchQueue.global().asyncAfter(deadline: .now() + 0.3, execute: commit)
        defer {
            commit.wait()
            other.close()
        }

        let store = try BackupStateStore(url: databaseURL)
        defer { store.close() }

        XCTAssertEqual(store.openOutcome, .opened)
        XCTAssertEqual(try store.dirtyGames().map(\.gameKey), ["abc"])
    }

    func testAnOpenThatFailsForAnotherReasonDeletesNothing() throws {
        // SQLite cannot open a folder, and that says nothing about a
        // corrupt file.
        let kept = databaseURL.appendingPathComponent("kept")
        try FileManager.default.createDirectory(at: databaseURL, withIntermediateDirectories: true)
        try Data().write(to: kept)

        XCTAssertThrowsError(try BackupStateStore(url: databaseURL))
        XCTAssertTrue(FileManager.default.fileExists(atPath: kept.path))
    }

    func testAnEmptyFileRebuildsAndStaysUsable() throws {
        try Data().write(to: databaseURL)

        let store = try BackupStateStore(url: databaseURL)
        defer { store.close() }

        XCTAssertEqual(store.openOutcome, .created)
        try store.markDirty(gameKey: "abc", targetIds: [targetId], at: now)
        XCTAssertEqual(try store.dirtyGames().map(\.gameKey), ["abc"])
    }

    // MARK: - The last uploaded manifest

    func testTheLastUploadedManifestComesBackWhole() throws {
        let store = try makeStore()
        defer { store.close() }
        let snapshot = manifest(hashes: [hash("one")])

        try store.recordUploadedManifest(
            snapshot, snapshotId: "20260501T000000Z-aabbcc",
            targetId: targetId, uploadedAt: now)
        let record = try store.lastUploadedManifest(
            targetId: targetId, gameKey: snapshot.gameKey)

        XCTAssertEqual(record?.manifest, snapshot)
        XCTAssertEqual(record?.snapshotId, "20260501T000000Z-aabbcc")
        XCTAssertEqual(record?.uploadedAt, now)
    }

    func testASecondManifestReplacesTheFirstForThatGame() throws {
        let store = try makeStore()
        defer { store.close() }
        let first = manifest(hashes: [hash("one")])
        let second = manifest(hashes: [hash("one"), hash("two")])

        try store.recordUploadedManifest(
            first, snapshotId: "20260501T000000Z-aaaaaa",
            targetId: targetId, uploadedAt: now)
        try store.recordUploadedManifest(
            second, snapshotId: "20260502T000000Z-bbbbbb",
            targetId: targetId, uploadedAt: now.addingTimeInterval(86_400))

        let record = try store.lastUploadedManifest(
            targetId: targetId, gameKey: first.gameKey)
        XCTAssertEqual(record?.snapshotId, "20260502T000000Z-bbbbbb")
    }

    // MARK: - Checkpoints, dirty flags, and pending deletions

    func testACheckpointHoldsTheBlobsOfItsOwnTargetAndGame() throws {
        let store = try makeStore()
        defer { store.close() }
        let one = ConfirmedBlob(hash: hash("one"), compression: .zlib)
        let two = ConfirmedBlob(hash: hash("two"), compression: .stored)
        try store.addCheckpointBlobs([one], targetId: "target-a", gameKey: "abc")
        try store.addCheckpointBlobs([two], targetId: "target-a", gameKey: "abc")
        try store.addCheckpointBlobs([one], targetId: "target-a", gameKey: "def")
        try store.addCheckpointBlobs([one], targetId: "target-b", gameKey: "abc")

        XCTAssertEqual(
            try store.checkpointBlobs(targetId: "target-a", gameKey: "abc"),
            [one, two].sorted { $0.hash < $1.hash })
        XCTAssertEqual(
            try store.checkpointBlobHashes(targetId: "target-a"), [one.hash, two.hash])
        XCTAssertEqual(try store.checkpointBlobHashes(targetId: "target-b"), [one.hash])

        try store.clearCheckpoint(targetId: "target-a", gameKey: "abc")

        XCTAssertEqual(try store.checkpointBlobs(targetId: "target-a", gameKey: "abc"), [])
        XCTAssertEqual(try store.checkpointBlobs(targetId: "target-a", gameKey: "def"), [one])
        XCTAssertEqual(try store.checkpointBlobs(targetId: "target-b", gameKey: "abc"), [one])

        try store.clearNamespaceState(targetId: "target-a")

        XCTAssertEqual(try store.checkpointBlobHashes(targetId: "target-a"), [])
        XCTAssertEqual(try store.checkpointBlobHashes(targetId: "target-b"), [one.hash])
    }

    func testABlobThatGoesUpAgainKeepsItsNewAlgorithm() throws {
        let store = try makeStore()
        defer { store.close() }
        let first = ConfirmedBlob(hash: hash("one"), compression: .zlib)
        let again = ConfirmedBlob(hash: hash("one"), compression: .stored)

        try store.addCheckpointBlobs([first], targetId: targetId, gameKey: "abc")
        try store.addCheckpointBlobs([again], targetId: targetId, gameKey: "abc")

        XCTAssertEqual(try store.checkpointBlobs(targetId: targetId, gameKey: "abc"), [again])
    }

    // MARK: - The checkpoint of a run an older build paused

    private func insertOldCheckpoint(
        _ raw: SQLiteDatabase, targetId: String, gameKey: String, blobs: String
    ) throws {
        try raw.run(
            "INSERT INTO run_checkpoint VALUES (?, ?, 's1', 10, '[\"Game/a\"]', ?, 1000)",
            [.text(targetId), .text(gameKey), .text(blobs)])
    }

    private func assertTheOldCheckpointsMoved(
        file: StaticString = #filePath, line: UInt = #line
    ) throws {
        let one = ConfirmedBlob(hash: hash("one"), compression: .zlib)
        let two = ConfirmedBlob(hash: hash("two"), compression: .stored)
        // The second open proves the move happens once.
        for _ in 0..<2 {
            let store = try BackupStateStore(url: databaseURL)
            defer { store.close() }
            XCTAssertEqual(store.openOutcome, .opened, file: file, line: line)
            XCTAssertEqual(
                try store.checkpointBlobs(targetId: "target-a", gameKey: "abc"),
                [one, two].sorted { $0.hash < $1.hash }, file: file, line: line)
            XCTAssertEqual(
                try store.checkpointBlobs(targetId: "target-a", gameKey: "def"), [two],
                file: file, line: line)
            XCTAssertEqual(
                try store.checkpointBlobs(targetId: "target-b", gameKey: "abc"), [one],
                file: file, line: line)
            XCTAssertEqual(
                try store.checkpointBlobHashes(targetId: "target-c"), [], file: file, line: line)
            XCTAssertEqual(
                try store.dirtyGames().map(\.gameKey).contains("kept"), true,
                file: file, line: line)
            XCTAssertFalse(
                try store.database.tableNames().contains("run_checkpoint"), file: file, line: line)
        }
    }

    private func insertOldCheckpoints(_ raw: SQLiteDatabase) throws {
        let one = "\"\(hash("one")):zlib\""
        let two = "\"\(hash("two")):stored\""
        try insertOldCheckpoint(raw, targetId: "target-a", gameKey: "abc", blobs: "[\(one),\(two)]")
        try insertOldCheckpoint(raw, targetId: "target-a", gameKey: "def", blobs: "[\(two)]")
        try insertOldCheckpoint(raw, targetId: "target-b", gameKey: "abc", blobs: "[\(one)]")
        try insertOldCheckpoint(raw, targetId: "target-c", gameKey: "abc", blobs: "[]")
        try insertOldCheckpoint(
            raw, targetId: "target-c", gameKey: "ghi", blobs: "[\"\(hash("one")):unknown\"]")
        try insertOldCheckpoint(raw, targetId: "target-c", gameKey: "def", blobs: "not a list")
    }

    func testVersion6KeepsEveryBlobOfAPausedRun() throws {
        let store = try BackupStateStore(url: databaseURL)
        try store.markDirty(gameKey: "kept", targetIds: ["target-a"], at: now)
        store.close()
        let raw = try SQLiteDatabase(url: databaseURL)
        try raw.replaceCheckpointWithVersion6()
        try insertOldCheckpoints(raw)
        raw.close()

        try assertTheOldCheckpointsMoved()
    }

    func testVersion5KeepsEveryBlobOfAPausedRun() throws {
        let raw = try SQLiteDatabase(url: databaseURL)
        try raw.execute(Self.version5Schema)
        try raw.execute(
            "INSERT INTO dirty_game (gameKey, markedAt, reason) VALUES ('kept', 1000, 'play')")
        try insertOldCheckpoints(raw)
        try raw.setUserVersion(5)
        raw.close()

        try assertTheOldCheckpointsMoved()
    }

    func testADirtyGameClears() throws {
        let store = try makeStore()
        defer { store.close() }

        try store.markDirty(gameKey: "abc", targetIds: [targetId], at: now)
        try store.markDirty(gameKey: "def", targetIds: [targetId], at: now)
        try store.clearDirty(targetId: targetId, gameKey: "abc", markedUpTo: now)

        XCTAssertEqual(try store.dirtyGames().map(\.gameKey), ["def"])
    }

    func testClearingOneTargetKeepsTheMarkOfTheOther() throws {
        let store = try makeStore()
        defer { store.close() }

        try store.markDirty(gameKey: "abc", targetIds: ["target-a", "target-b"], at: now)
        try store.clearDirty(targetId: "target-a", gameKey: "abc", markedUpTo: now)

        XCTAssertEqual(
            try store.dirtyGames(), [DirtyMark(targetId: "target-b", gameKey: "abc", markedAt: now)])
    }

    func testADirtyMarkAfterTheScanStays() throws {
        let store = try makeStore()
        defer { store.close() }

        try store.markDirty(gameKey: "abc", targetIds: [targetId], at: now)
        try store.clearDirty(
            targetId: targetId, gameKey: "abc", markedUpTo: now.addingTimeInterval(-1))

        XCTAssertEqual(try store.dirtyGames().map(\.gameKey), ["abc"])
    }

    func testAPendingDeletionWaitsForTheNextRun() throws {
        let store = try makeStore()
        defer { store.close() }
        let deletion = PendingDeletion(
            targetId: targetId,
            gameKey: "abc",
            requestedAt: now)

        try store.addPendingDeletion(deletion)
        var again = deletion
        again.requestedAt = now.addingTimeInterval(3600)
        try store.addPendingDeletion(again)

        XCTAssertEqual(try store.pendingDeletions(targetId: targetId), [deletion])
        try store.clearPendingDeletion(targetId: targetId, gameKey: "abc")
        XCTAssertEqual(try store.pendingDeletions(targetId: targetId), [])
    }

    func testAStalenessClockRoundTrips() throws {
        let store = try makeStore()
        defer { store.close() }
        let clock = StalenessClock(targetId: targetId, gameKey: "abc", lastSuccessAt: now)

        try store.saveStaleness(clock)

        XCTAssertEqual(try store.staleness(targetId: targetId, gameKey: "abc"), clock)
        XCTAssertNil(try store.staleness(targetId: targetId, gameKey: "def"))
    }

    func testRemovingATargetLeavesTheOtherTargetAlone() throws {
        let store = try makeStore()
        defer { store.close() }
        let snapshot = manifest(hashes: [hash("one")])
        for target in [targetId, "target-dropbox"] {
            try store.recordUploadedManifest(
                snapshot, snapshotId: "20260501T000000Z-aabbcc",
                targetId: target, uploadedAt: now)
        }

        try store.removeTarget(targetId: targetId)

        XCTAssertNil(
            try store.lastUploadedManifest(targetId: targetId, gameKey: snapshot.gameKey))
        XCTAssertNotNil(
            try store.lastUploadedManifest(
                targetId: "target-dropbox", gameKey: snapshot.gameKey))
    }

    // MARK: - Intent records, per 6.5

    func testTheIntentRecordsSurviveACloseAndAReopen() throws {
        let records = [
            BackupIntentRecord(
                targetId: targetId, gameKey: "def",
                work: .run(uploadedBytes: 250 * 1024 * 1024, remainingBytes: 1024), createdAt: now),
            BackupIntentRecord(
                targetId: targetId, gameKey: "ghi",
                work: .restore(.replaceTheTree, movedAsideTree: "Game (replaced)"), createdAt: now),
        ]

        let first = try BackupStateStore(url: databaseURL)
        for record in records {
            try first.saveIntent(record)
        }
        first.close()

        let second = try BackupStateStore(url: databaseURL)
        defer { second.close() }
        for record in records {
            XCTAssertEqual(try second.intent(kind: record.kind), record)
        }
    }

    func testARestoreRecordKeepsItsScope() throws {
        let store = try makeStore()
        defer { store.close() }
        let record = BackupIntentRecord(
            targetId: targetId, gameKey: "jkl",
            work: .restore(.restore(.savesAndSettings), movedAsideTree: nil), createdAt: now)

        try store.saveIntent(record)

        XCTAssertEqual(try store.intent(kind: .interruptedRestore), record)
    }

    func testTheResumeQuestionFloorIs100MB() {
        XCTAssertEqual(BackupIntentRecord.resumeQuestionFloorBytes, 100 * 1024 * 1024)
    }

    func testAnInterruptedRunUnderTheFloorRecoversSilently() {
        let record = BackupIntentRecord(
            targetId: targetId,
            work: .run(uploadedBytes: BackupIntentRecord.resumeQuestionFloorBytes - 1, remainingBytes: 0),
            createdAt: now)

        XCTAssertFalse(record.asksAtNextLaunch)
    }

    func testAnInterruptedRunAtTheFloorAsks() {
        let record = BackupIntentRecord(
            targetId: targetId,
            work: .run(uploadedBytes: BackupIntentRecord.resumeQuestionFloorBytes, remainingBytes: 0),
            createdAt: now)

        XCTAssertTrue(record.asksAtNextLaunch)
    }

    func testAnInterruptedRestoreAsksWhateverItsSize() {
        let record = BackupIntentRecord(
            targetId: targetId, work: .restore(.restore(.wholeGame), movedAsideTree: nil),
            createdAt: now)

        XCTAssertTrue(record.asksAtNextLaunch)
    }

    func testTheSameInterruptionNeverAsksTwice() throws {
        let store = try BackupStateStore(url: databaseURL)
        try store.saveIntent(
            BackupIntentRecord(
                targetId: targetId,
                work: .run(uploadedBytes: 250 * 1024 * 1024, remainingBytes: 0), createdAt: now))
        XCTAssertEqual(try store.intent(kind: .interruptedRun)?.asksAtNextLaunch, true)

        try store.markIntentAsked(kind: .interruptedRun)
        store.close()

        let second = try BackupStateStore(url: databaseURL)
        defer { second.close() }
        XCTAssertEqual(try second.intent(kind: .interruptedRun)?.asked, true)
        XCTAssertEqual(try second.intent(kind: .interruptedRun)?.asksAtNextLaunch, false)
    }

    func testClearingAnIntentLeavesTheOtherKinds() throws {
        let store = try makeStore()
        defer { store.close() }
        try store.saveIntent(
            BackupIntentRecord(
                targetId: targetId, work: .run(uploadedBytes: 0, remainingBytes: 0), createdAt: now))
        try store.saveIntent(
            BackupIntentRecord(
                targetId: targetId, work: .restore(.restore(.wholeGame), movedAsideTree: nil),
                createdAt: now))

        try store.clearIntent(kind: .interruptedRun)

        XCTAssertNil(try store.intent(kind: .interruptedRun))
        XCTAssertNotNil(try store.intent(kind: .interruptedRestore))
    }

    // MARK: - Run history, per 6.6

    private func run(_ id: String, daysAgo: Double, outcome: BackupRunOutcome) -> BackupRunRecord {
        BackupRunRecord(
            id: id,
            targetId: targetId,
            startedAt: now.addingTimeInterval(-daysAgo * 86_400),
            end: BackupRunEnd(
                outcome: outcome, finishedAt: now.addingTimeInterval(-daysAgo * 86_400 + 60),
                detail: outcome == .failed ? "the target refused the write" : nil),
            uploadedBytes: 2048,
            gameCount: 3)
    }

    func testTheRetentionIs90Days() {
        XCTAssertEqual(BackupRunRecord.retention, 90 * 86_400)
    }

    func testANewRunDropsARowPast90DaysAndKeepsOneAt89() throws {
        let store = try makeStore()
        defer { store.close() }
        try store.recordRun(run("old", daysAgo: 91, outcome: .success))
        try store.recordRun(run("edge", daysAgo: 89, outcome: .success))

        try store.recordRun(run("new", daysAgo: 0, outcome: .success))

        XCTAssertEqual(try store.runHistory().map(\.id), ["new", "edge"])
    }

    func testAFailedRunKeepsItsLine() throws {
        // The row is the only written record of a transient failure,
        // which is what makes the quiet-failure rule of 7.11 safe.
        let store = try makeStore()
        defer { store.close() }

        try store.recordRun(run("failed", daysAgo: 1, outcome: .failed))

        let record = try store.runHistory().first
        XCTAssertEqual(record?.end?.outcome, .failed)
        XCTAssertEqual(record?.end?.detail, "the target refused the write")
    }

    func testRunHistoryIsOneGlobalListNewestFirst() throws {
        let store = try makeStore()
        defer { store.close() }
        try store.recordRun(run("older", daysAgo: 3, outcome: .success))
        try store.recordRun(run("newer", daysAgo: 1, outcome: .partial))
        var other = run("other-target", daysAgo: 2, outcome: .success)
        other.targetId = "target-dropbox"
        try store.recordRun(other)

        XCTAssertEqual(
            try store.runHistory().map(\.id), ["newer", "other-target", "older"])
    }

    func testRecordingTheSameRunAgainUpdatesItsRow() throws {
        let store = try makeStore()
        defer { store.close() }
        var record = run("live", daysAgo: 0, outcome: .success)
        record.end = nil
        try store.recordRun(record)
        XCTAssertEqual(try store.runHistory(), [record])

        record.end = BackupRunEnd(outcome: .failed, finishedAt: now, detail: "the network went away")
        try store.recordRun(record)

        XCTAssertEqual(try store.runHistory(), [record])
    }
    // MARK: - The scheduler's own state, per SPEC 7.10 and 7.11

    func testTheInterruptedRunTallySurvivesAReopen() throws {
        let first = try BackupStateStore(url: databaseURL)
        XCTAssertEqual(try first.interruptedRunTally().count, 0)
        try first.saveInterruptedRunTally(InterruptedRunTally(count: 3))
        first.close()

        let second = try BackupStateStore(url: databaseURL)
        defer { second.close() }
        XCTAssertEqual(try second.interruptedRunTally().count, 3)
    }

    func testTheNotificationLedgerRoundTrips() throws {
        let store = try BackupStateStore(url: nil)
        defer { store.close() }
        XCTAssertEqual(try store.notificationLedger(), BackupNotificationLedger())
        var ledger = BackupNotificationLedger()
        _ = ledger.post(causes: [.signInDead], targetId: "t1")
        _ = ledger.post(causes: [.deviceStorageLow], targetId: "t2")
        try store.saveNotificationLedger(ledger)
        XCTAssertEqual(try store.notificationLedger(), ledger)
    }

    func testRemovingATargetArmsItsNotificationsAgain() throws {
        let store = try BackupStateStore(url: nil)
        defer { store.close() }
        var ledger = BackupNotificationLedger()
        _ = ledger.post(causes: [.signInDead, .deviceStorageLow], targetId: "icloud-drive")
        try store.saveNotificationLedger(ledger)

        try store.removeTarget(targetId: "icloud-drive")

        var after = try store.notificationLedger()
        XCTAssertEqual(
            after.post(causes: [.signInDead, .deviceStorageLow], targetId: "icloud-drive"),
            [.signInDead])
    }

    func testThePartialTallyReplacesRatherThanMerges() throws {
        let store = try BackupStateStore(url: nil)
        defer { store.close() }
        try store.savePartialTally(
            ["Game/a.rvdata2": 2, "Game/b.rvdata2": 1], targetId: "t1", gameKey: "g")
        XCTAssertEqual(
            try store.partialTally(targetId: "t1", gameKey: "g"),
            ["Game/a.rvdata2": 2, "Game/b.rvdata2": 1])
        try store.savePartialTally(["Game/a.rvdata2": 3], targetId: "t1", gameKey: "g")
        XCTAssertEqual(
            try store.partialTally(targetId: "t1", gameKey: "g"), ["Game/a.rvdata2": 3])
    }

    func testRemovingATargetDropsItsPartialTally() throws {
        let store = try BackupStateStore(url: nil)
        defer { store.close() }
        try store.savePartialTally(["Game/a.rvdata2": 2], targetId: "t1", gameKey: "g")
        try store.removeTarget(targetId: "t1")
        XCTAssertEqual(try store.partialTally(targetId: "t1", gameKey: "g"), [:])
    }

    // MARK: - What the target row shows, per 13.5 and 13.6

    func testATargetFailureOutlivesTheRunThatLeftIt() throws {
        let store = try BackupStateStore(url: nil)
        defer { store.close() }
        try store.recordTargetFailure(
            targetId: "t1", failure: .blockedByPermissions(reason: "no write right"), at: now)
        let status = try store.targetStatus(targetId: "t1")
        XCTAssertEqual(
            status?.lastFailure,
            TargetFailureRecord(failure: .blockedByPermissions(reason: "no write right"), at: now))
    }

    func testTheStoreKeepsWhyATargetWasUnreachable() throws {
        let store = try BackupStateStore(url: nil)
        defer { store.close() }
        for cause in [UnreachableCause.noAnswer, .serverError, .busy] {
            try store.recordTargetFailure(targetId: "t1", failure: .unreachable(cause), at: now)
            XCTAssertEqual(try store.targetStatus(targetId: "t1")?.lastFailure?.failure, .unreachable(cause))
        }
    }

    func testARunThatReachesTheTargetClearsTheFailure() throws {
        let store = try BackupStateStore(url: nil)
        defer { store.close() }
        try store.recordTargetFailure(targetId: "t1", failure: .unreachable(), at: now)
        try store.recordTargetFailure(targetId: "t1", failure: nil, at: now)
        let status = try store.targetStatus(targetId: "t1")
        XCTAssertNil(status?.lastFailure)
    }

    func testTheSpaceQueryAnswerAndTheFailureKeepTheirOwnColumns() throws {
        let store = try BackupStateStore(url: nil)
        defer { store.close() }
        try store.recordTargetQuota(
            targetId: "t1", reading: QuotaReading(usedBytes: 400, limitBytes: 1_000))
        try store.recordTargetFailure(targetId: "t1", failure: .needsSignIn, at: now)
        let status = try store.targetStatus(targetId: "t1")
        XCTAssertEqual(status?.quota, QuotaReading(usedBytes: 400, limitBytes: 1_000))
        XCTAssertEqual(status?.lastFailure?.failure, .needsSignIn)
    }

    func testAFailureOfAnUnknownKindLeavesNoFailureAndNoTime() throws {
        let first = try BackupStateStore(url: databaseURL)
        try first.recordTargetFailure(targetId: "t1", failure: .needsSignIn, at: now)
        first.close()
        let raw = try SQLiteDatabase(url: databaseURL)
        try raw.execute("UPDATE target_status SET failureKind = 'a-kind-from-a-newer-build'")
        raw.close()

        let store = try BackupStateStore(url: databaseURL)
        defer { store.close() }

        XCTAssertNil(try store.targetStatus(targetId: "t1")?.lastFailure)
    }

    func testUsageSumsTheNewestManifestOfEachGameBiggestFirst() throws {
        let store = try BackupStateStore(url: nil)
        defer { store.close() }
        try store.recordUploadedManifest(
            manifest(containerFolderName: "Yume Nikki", hashes: [hash("a")]),
            snapshotId: "s1", targetId: "t1", uploadedAt: now)
        try store.recordUploadedManifest(
            manifest(containerFolderName: "Ib", hashes: [hash("b"), hash("c")]),
            snapshotId: "s2", targetId: "t1", uploadedAt: now)
        XCTAssertEqual(
            try store.usage(targetId: "t1"),
            [
                TargetGameUsage(
                    gameKey: BackupKeys.gameKey(containerFolderName: "Ib"), bytes: 4096),
                TargetGameUsage(
                    gameKey: BackupKeys.gameKey(containerFolderName: "Yume Nikki"), bytes: 2048),
            ])
    }

    // MARK: - The saved size of each manifest

    private func sizedManifest(_ folderName: String, _ sizes: [Int64]) -> SnapshotManifest {
        var made = manifest(containerFolderName: folderName, hashes: sizes.map { hash("\($0)") })
        for index in sizes.indices { made.entries[index].size = sizes[index] }
        return made
    }

    /// The sum each manifest gives when it is decoded, straight from
    /// the rows.
    private func decodedUsage(_ database: SQLiteDatabase, targetId: String) throws -> [String: Int64] {
        let rows = try database.query(
            "SELECT gameKey, manifest FROM uploaded_manifest WHERE targetId = ?", [.text(targetId)])
        var usage: [String: Int64] = [:]
        for row in rows {
            guard let key = row[0].string, let payload = row[1].data,
                let manifest = try? SnapshotManifest.decode(json: payload)
            else { continue }
            usage[key] = manifest.entries.reduce(0) { $0 + $1.size }
        }
        return usage
    }

    private func savedSizes(_ database: SQLiteDatabase, targetId: String) throws -> [String: Int64] {
        let rows = try database.query(
            "SELECT gameKey, bytes FROM manifest_size WHERE targetId = ?", [.text(targetId)])
        return Dictionary(uniqueKeysWithValues: rows.map { ($0[0].string!, $0[1].int64!) })
    }

    private func damageTheManifest(_ database: SQLiteDatabase, targetId: String, gameKey: String) throws {
        try database.run(
            "UPDATE uploaded_manifest SET manifest = x'7b' WHERE targetId = ? AND gameKey = ?",
            [.text(targetId), .text(gameKey)])
    }

    func testTheUsageEqualsTheDecodedManifestsAfterRandomChanges() throws {
        struct Seeded: RandomNumberGenerator {
            var state: UInt64
            mutating func next() -> UInt64 {
                state = state &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
                return state ^ (state >> 32)
            }
        }
        let targets = ["target-a", "target-b"]
        let games = ["Ib", "Yume Nikki", "OFF", "Mad Father"]
        for seed in 1...8 as ClosedRange<UInt64> {
            var random = Seeded(state: seed)
            var store = try BackupStateStore(url: databaseURL)
            defer {
                store.close()
                BackupStateStore.removeDatabaseFiles(at: databaseURL)
            }
            for step in 0..<150 {
                let target = targets.randomElement(using: &random)!
                let game = games.randomElement(using: &random)!
                let gameKey = BackupKeys.gameKey(containerFolderName: game)
                let change = Int.random(in: 0..<16, using: &random)
                switch change {
                case 0..<7:
                    let sizes = (0..<Int.random(in: 0...4, using: &random)).map { _ in
                        Int64.random(in: 0...5_000_000_000, using: &random)
                    }
                    try store.recordUploadedManifest(
                        sizedManifest(game, sizes), snapshotId: "s\(step)", targetId: target,
                        uploadedAt: now)
                case 7..<9:
                    try store.clearUploadedManifest(targetId: target, gameKey: gameKey)
                case 9:
                    try store.clearNamespaceState(targetId: target)
                case 10:
                    try store.removeTarget(targetId: target)
                case 11..<13:
                    try store.saveMissingManifestSizes()
                case 13:
                    // A count that stopped in the middle.
                    try store.database.run(
                        "DELETE FROM manifest_size WHERE gameKey = ?", [.text(gameKey)])
                case 14:
                    // An unreadable manifest of an older build.
                    try store.database.run(
                        "DELETE FROM manifest_size WHERE targetId = ? AND gameKey = ?",
                        [.text(target), .text(gameKey)])
                    try damageTheManifest(store.database, targetId: target, gameKey: gameKey)
                default:
                    // An older file takes the place of this one.
                    try store.database.replaceSizesWithVersion7()
                    store.close()
                    store = try BackupStateStore(url: databaseURL)
                    XCTAssertEqual(store.openOutcome, .opened)
                }
                for target in targets {
                    let decoded = try decodedUsage(store.database, targetId: target)
                    let usage = try store.usage(targetId: target)
                    let note = "seed \(seed), step \(step), change \(change)"
                    XCTAssertEqual(
                        Dictionary(uniqueKeysWithValues: usage.map { ($0.gameKey, $0.bytes) }), decoded,
                        note)
                    for game in games {
                        let gameKey = BackupKeys.gameKey(containerFolderName: game)
                        XCTAssertEqual(
                            try store.storedBytes(targetId: target, gameKey: gameKey),
                            decoded[gameKey] ?? 0, note)
                    }
                    for (gameKey, bytes) in try savedSizes(store.database, targetId: target) {
                        XCTAssertEqual(bytes, decoded[gameKey], note)
                    }
                }
            }
        }
    }

    func testUsageReadsNoManifestThatHasASavedSize() throws {
        let store = try makeStore()
        defer { store.close() }
        let snapshot = sizedManifest("Ib", [10, 20])
        try store.recordUploadedManifest(
            snapshot, snapshotId: "s1", targetId: "t1", uploadedAt: now)
        // A read of the manifest now finds no size.
        try damageTheManifest(store.database, targetId: "t1", gameKey: snapshot.gameKey)

        XCTAssertEqual(
            try store.usage(targetId: "t1"), [TargetGameUsage(gameKey: snapshot.gameKey, bytes: 30)])
        XCTAssertEqual(try store.storedBytes(targetId: "t1", gameKey: snapshot.gameKey), 30)
        let plan = try store.database.query(
            """
            EXPLAIN QUERY PLAN SELECT m.gameKey, s.bytes FROM uploaded_manifest AS m
            LEFT JOIN manifest_size AS s ON s.targetId = m.targetId AND s.gameKey = m.gameKey
            WHERE m.targetId = 't1'
            """
        ).compactMap { $0.last?.string }
        XCTAssertTrue(plan.contains { $0.contains("m USING COVERING INDEX") }, "\(plan)")
    }

    /// Makes a file of version 7 with two readable manifests on each
    /// of two targets and one that does not decode.
    private func makeVersion7File() throws {
        let store = try BackupStateStore(url: databaseURL)
        for target in ["t1", "t2"] {
            try store.recordUploadedManifest(
                sizedManifest("Ib", [10, 20]), snapshotId: "s1", targetId: target, uploadedAt: now)
            try store.recordUploadedManifest(
                sizedManifest("OFF", [5]), snapshotId: "s1", targetId: target, uploadedAt: now)
        }
        let damaged = sizedManifest("Damaged", [7])
        try store.recordUploadedManifest(
            damaged, snapshotId: "s1", targetId: "t1", uploadedAt: now)
        try damageTheManifest(store.database, targetId: "t1", gameKey: damaged.gameKey)
        try store.database.replaceSizesWithVersion7()
        store.close()
    }

    private let ibKey = BackupKeys.gameKey(containerFolderName: "Ib")
    private let offKey = BackupKeys.gameKey(containerFolderName: "OFF")
    private let damagedKey = BackupKeys.gameKey(containerFolderName: "Damaged")

    private func assertVersion7Usage(
        _ store: BackupStateStore, file: StaticString = #filePath, line: UInt = #line
    ) throws {
        for target in ["t1", "t2"] {
            XCTAssertEqual(
                try store.usage(targetId: target),
                [
                    TargetGameUsage(gameKey: ibKey, bytes: 30),
                    TargetGameUsage(gameKey: offKey, bytes: 5),
                ], file: file, line: line)
        }
        XCTAssertEqual(
            try store.storedBytes(targetId: "t1", gameKey: damagedKey), 0, file: file, line: line)
    }

    func testTheOpenOfVersion7CountsNoManifestAndTheUsageStaysTheSame() throws {
        try makeVersion7File()

        let store = try BackupStateStore(url: databaseURL)
        defer { store.close() }

        XCTAssertEqual(store.openOutcome, .opened)
        XCTAssertEqual(try savedSizes(store.database, targetId: "t1"), [:])
        try assertVersion7Usage(store)

        try store.saveMissingManifestSizes()

        XCTAssertEqual(
            try savedSizes(store.database, targetId: "t1"), [ibKey: 30, offKey: 5])
        XCTAssertEqual(
            try savedSizes(store.database, targetId: "t2"), [ibKey: 30, offKey: 5])
        try assertVersion7Usage(store)
    }

    func testVersion5And6ReachTheSavedSizes() throws {
        for version in [5, 6] as [Int32] {
            BackupStateStore.removeDatabaseFiles(at: databaseURL)
            let snapshot = sizedManifest("Ib", [10, 20])
            let raw = try SQLiteDatabase(url: databaseURL)
            if version == 5 {
                try raw.execute(Self.version5Schema)
                try raw.setUserVersion(5)
            } else {
                raw.close()
                try BackupStateStore(url: databaseURL).close()
            }
            let old = try SQLiteDatabase(url: databaseURL)
            if version == 6 { try old.replaceCheckpointWithVersion6() }
            try old.run(
                "INSERT INTO uploaded_manifest VALUES ('t1', ?, 's1', ?, 1000)",
                [.text(snapshot.gameKey), .blob(try snapshot.jsonData())])
            old.close()
            raw.close()

            let store = try BackupStateStore(url: databaseURL)
            defer { store.close() }

            XCTAssertEqual(store.openOutcome, .opened, "version \(version)")
            XCTAssertEqual(try store.storedBytes(targetId: "t1", gameKey: snapshot.gameKey), 30)
            try store.saveMissingManifestSizes()
            XCTAssertEqual(
                try savedSizes(store.database, targetId: "t1"), [snapshot.gameKey: 30],
                "version \(version)")
        }
    }

    func testASizeCountThatStopsInTheMiddleGoesOnFromThere() throws {
        try makeVersion7File()
        let store = try BackupStateStore(url: databaseURL)
        try store.database.run(
            """
            CREATE TRIGGER stop BEFORE INSERT ON manifest_size
            WHEN (SELECT COUNT(*) FROM manifest_size) = 2 BEGIN SELECT RAISE(ABORT, 'stopped'); END
            """)
        XCTAssertThrowsError(try store.saveMissingManifestSizes())
        try store.database.run("DROP TRIGGER stop")
        store.close()

        let next = try BackupStateStore(url: databaseURL)
        defer { next.close() }
        XCTAssertEqual(
            try next.database.query("SELECT COUNT(*) FROM manifest_size"), [[.integer(2)]])
        try assertVersion7Usage(next)

        try next.saveMissingManifestSizes()

        XCTAssertEqual(
            try next.database.query("SELECT COUNT(*) FROM manifest_size"), [[.integer(4)]])
        try assertVersion7Usage(next)
    }

    func testALateSizeOfAReplacedOrDeletedManifestIsNotSaved() throws {
        try makeVersion7File()
        let store = try BackupStateStore(url: databaseURL)
        defer { store.close() }
        let ib = try XCTUnwrap(try store.lastUploadedManifest(targetId: "t1", gameKey: ibKey))
        let off = try XCTUnwrap(try store.lastUploadedManifest(targetId: "t1", gameKey: offKey))
        try store.recordUploadedManifest(
            sizedManifest("Ib", [100]), snapshotId: "s2", targetId: "t1", uploadedAt: now)
        try store.clearUploadedManifest(targetId: "t1", gameKey: offKey)

        try store.saveMissingSize(of: ib)
        try store.saveMissingSize(of: off)

        XCTAssertEqual(try savedSizes(store.database, targetId: "t1"), [ibKey: 100])

        // The replacement can come from a build that saves no size.
        try store.database.run("DELETE FROM manifest_size")
        try store.saveMissingSize(of: ib)
        XCTAssertEqual(try savedSizes(store.database, targetId: "t1"), [:])

        // The replacement can also keep the snapshot id.
        try store.recordUploadedManifest(
            sizedManifest("Ib", [7]), snapshotId: ib.snapshotId, targetId: "t1", uploadedAt: now)
        try store.saveMissingSize(of: ib)
        XCTAssertEqual(try savedSizes(store.database, targetId: "t1"), [ibKey: 7])
    }

    func testRemovingATargetDropsItsStatus() throws {
        let store = try BackupStateStore(url: nil)
        defer { store.close() }
        try store.recordTargetFailure(targetId: "t1", failure: .needsSignIn, at: now)
        try store.removeTarget(targetId: "t1")
        XCTAssertNil(try store.targetStatus(targetId: "t1"))
    }

    /// `removeTarget` derives its table list from the schema, so a
    /// table added later is covered. This writes one row into every
    /// table that files rows under a target, then reads them all
    /// back empty.
    func testRemovingATargetEmptiesEveryTableThatFilesRowsUnderIt() throws {
        let store = try makeStore()
        defer { store.close() }
        let snapshot = manifest(hashes: [hash("one")])
        let gameKey = snapshot.gameKey

        try store.recordUploadedManifest(
            snapshot, snapshotId: "s1", targetId: targetId, uploadedAt: now)
        try store.addCheckpointBlobs(
            [ConfirmedBlob(hash: hash("one"), compression: .zlib)],
            targetId: targetId, gameKey: gameKey)
        try store.recordSnapshot(
            SnapshotLedgerEntry(
                targetId: targetId, gameKey: gameKey, snapshotId: "s1", createdAt: now))
        try store.recordSweep(targetId: targetId, at: now)
        try store.recordTargetFailure(targetId: targetId, failure: .needsSignIn, at: now)
        try store.addPendingDeletion(
            PendingDeletion(targetId: targetId, gameKey: gameKey, requestedAt: now))
        try store.saveStaleness(
            StalenessClock(targetId: targetId, gameKey: gameKey, lastSuccessAt: now))
        try store.recordRun(
            BackupRunRecord(
                id: "r1", targetId: targetId, startedAt: now,
                end: BackupRunEnd(outcome: .success, finishedAt: now)))
        try store.saveIntent(
            BackupIntentRecord(
                targetId: targetId, gameKey: gameKey,
                work: .run(uploadedBytes: 0, remainingBytes: 0), createdAt: now))
        try store.savePartialTally(
            ["Game/Save0.rvdata2": 2], targetId: targetId, gameKey: gameKey)

        try store.removeTarget(targetId: targetId)

        XCTAssertNil(try store.lastUploadedManifest(targetId: targetId, gameKey: gameKey))
        XCTAssertEqual(try store.checkpointBlobs(targetId: targetId, gameKey: gameKey), [])
        XCTAssertEqual(try store.snapshots(targetId: targetId, gameKey: gameKey), [])
        XCTAssertNil(try store.lastSweep(targetId: targetId))
        XCTAssertNil(try store.targetStatus(targetId: targetId))
        XCTAssertEqual(try store.pendingDeletions(targetId: targetId), [])
        XCTAssertNil(try store.staleness(targetId: targetId, gameKey: gameKey))
        XCTAssertEqual(try store.runHistory(), [])
        XCTAssertNil(try store.intent(kind: .interruptedRun))
        XCTAssertEqual(try store.partialTally(targetId: targetId, gameKey: gameKey), [:])
    }

    func testRecordingASnapshotAgainKeepsItsOneOffMark() throws {
        let store = try makeStore()
        defer { store.close() }
        let oneOff = SnapshotLedgerEntry(
            targetId: targetId, gameKey: "game", snapshotId: "s1", createdAt: now, isOneOff: true)
        try store.recordSnapshot(oneOff)

        try store.recordSnapshot(
            SnapshotLedgerEntry(
                targetId: targetId, gameKey: "game", snapshotId: "s1", createdAt: now))

        XCTAssertEqual(try store.snapshots(targetId: targetId, gameKey: "game"), [oneOff])
    }
}

extension SQLiteDatabase {
    /// Gives a file of this build the tables of version 7, which had
    /// no manifest sizes.
    func replaceSizesWithVersion7() throws {
        try execute("DROP TABLE manifest_size")
        try setUserVersion(7)
    }

    /// Gives a file of this build the checkpoint table of version 6,
    /// empty.
    func replaceCheckpointWithVersion6() throws {
        try replaceSizesWithVersion7()
        try execute("DROP TABLE checkpoint_blob")
        try execute(
            """
            CREATE TABLE run_checkpoint (
                targetId TEXT NOT NULL,
                gameKey TEXT NOT NULL,
                snapshotId TEXT NOT NULL,
                uploadedBytes INTEGER NOT NULL,
                pendingPaths TEXT NOT NULL,
                confirmedBlobs TEXT NOT NULL,
                updatedAt REAL NOT NULL,
                PRIMARY KEY (targetId, gameKey)
            )
            """)
        try setUserVersion(6)
    }
}
