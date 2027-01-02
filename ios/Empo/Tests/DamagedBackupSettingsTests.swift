// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Mateo M. Additional terms apply: see ADDITIONAL-TERMS.md.

import GameProbe
import XCTest

@testable import Empo

/// These tests write the real files of the test host, so each one puts the files back at the end.
@MainActor
final class DamagedBackupSettingsTests: XCTestCase {

    private let damaged = Data("{\"mode\":".utf8)
    private var saved: [URL: Data?] = [:]
    private var namesBefore: [URL: Set<String>] = [:]
    private var container: GameContainer!
    private var namespaceBefore = ""

    private var layout: BackupRootLayout { BackupRoot.layout }
    private var conflictsFile: URL {
        layout.applicationSupport.appendingPathComponent(WriterConflicts.fileName)
    }
    private var intentFile: URL {
        container.empoStateURL.appendingPathComponent(GameBackupIntent.fileName)
    }

    override func setUp() async throws {
        try await super.setUp()
        XCTAssertTrue(BackupRoot.prepare())
        let kept = [
            conflictsFile, layout.targetsFile,
            layout.applicationSupport.appendingPathComponent(SyncState.fileName),
            layout.root.appendingPathComponent("ledger-rebuild.json"),
            layout.root.appendingPathComponent("namespace-clear.json"),
            layout.syncDocumentFile,
        ]
        for url in kept {
            saved[url] = try? Data(contentsOf: url)
        }
        for directory in [layout.applicationSupport, layout.root] {
            namesBefore[directory] = names(in: directory)
        }
        namespaceBefore = try BackupKeychain.namespaceId()
        container = GameContainer(folderName: "damaged-settings-\(UUID().uuidString)")
        try FileManager.default.createDirectory(
            at: container.empoStateURL, withIntermediateDirectories: true)
    }

    override func tearDown() async throws {
        try? FileManager.default.removeItem(at: rebuildList)
        try? BackupKeychain.adoptNamespaceId(namespaceBefore)
        for (url, data) in saved {
            if let data {
                try? data.write(to: url, options: .atomic)
            } else {
                try? FileManager.default.removeItem(at: url)
            }
        }
        for (directory, before) in namesBefore {
            for name in names(in: directory).subtracting(before) {
                try? FileManager.default.removeItem(at: directory.appendingPathComponent(name))
            }
        }
        try? FileManager.default.removeItem(at: container.url)
        try await super.tearDown()
    }

    func testAStoppedRunOverDamagedWriterAnswersLeavesAQuestionOnTheBackupsScreen() async throws {
        let target = try addATarget()
        try damaged.write(to: conflictsFile)

        try BackupPass.recordTheWriterAnswers(
            targetId: target.id, answerAtStart: nil,
            result: runResult(stop: .writerConflict(otherDevice)))

        let model = BackupsScreenModel()
        await model.refresh()

        XCTAssertEqual(model.writerQuestions.map(\.deviceName), ["Other iPad"])
        XCTAssertEqual(try damagedCopies(of: conflictsFile), [damaged])
    }

    func testAStoppedRunOverAnswersDamagedDuringTheRunStillLeavesAQuestion() async throws {
        let target = try addATarget()
        try damaged.write(to: conflictsFile)

        try BackupPass.recordTheWriterAnswers(
            targetId: target.id, answerAtStart: .takeOver,
            result: runResult(stop: .writerConflict(otherDevice)))

        let model = BackupsScreenModel()
        await model.refresh()
        XCTAssertEqual(model.writerQuestions.map(\.deviceName), ["Other iPad"])
    }

    func testAnAnswerGivenDuringARunStaysAfterTheRun() throws {
        let target = try addATarget()
        var conflicts = WriterConflicts()
        conflicts.runEnded(targetId: target.id, stop: .writerConflict(otherDevice), didSplit: false)
        try conflicts.write(applicationSupport: layout.applicationSupport)

        var answered = try BackupRoot.writerConflicts()
        answered.answer(targetId: target.id, resolution: .takeOver)
        try answered.write(applicationSupport: layout.applicationSupport)
        try BackupPass.recordTheWriterAnswers(
            targetId: target.id, answerAtStart: nil,
            result: runResult(stop: .writerConflict(otherDevice)))

        XCTAssertEqual(try BackupRoot.writerConflicts().answer(for: target.id), .takeOver)
    }

    func testTheBackupsScreenKeepsItsLocationsWhenTheListDoesNotRead() async throws {
        let target = try addATarget()
        let model = BackupsScreenModel(iCloudAvailability: { .ready })
        await model.refresh()
        // A folder in place of the file makes every read of the list fail.
        let list = layout.targetsFile
        try FileManager.default.removeItem(at: list)
        try FileManager.default.createDirectory(at: list, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: list) }

        await model.refresh()

        XCTAssertTrue(model.items?.contains { $0.descriptor.id == target.id } ?? false)
        XCTAssertEqual(model.targetsFile, .didNotOpen)
    }

    func testTheFirstOpenOfTheBackupsScreenSaysWhenTheListDoesNotRead() async throws {
        let list = layout.targetsFile
        try? FileManager.default.removeItem(at: list)
        try FileManager.default.createDirectory(at: list, withIntermediateDirectories: true)
        let model = BackupsScreenModel(iCloudAvailability: { .ready })

        await model.refresh()
        XCTAssertNil(model.items)
        XCTAssertEqual(model.targetsFile, .didNotOpen)

        try FileManager.default.removeItem(at: list)
        let target = try addATarget()
        await model.refresh()
        XCTAssertEqual(model.targetsFile, .read)
        XCTAssertEqual(model.items?.map(\.descriptor.id), [target.id])
    }

    func testTheBackupSheetAsksForTheModeAgainOverADamagedSettingsFile() async throws {
        try damaged.write(to: intentFile)
        try FileManager.default.createDirectory(
            at: container.gameURL, withIntermediateDirectories: true)
        try Data(repeating: 1, count: 4096).write(
            to: container.gameURL.appendingPathComponent("Game.ini"))
        let model = BackupSheetModel(container: container, gameName: "Test")

        await model.load()
        XCTAssertTrue(model.settingsUnread)
        XCTAssertNil(model.editor)
        XCTAssertGreaterThan(model.fullBytes, 0, "The question must show the size of the game")

        await model.setMode(.slim)
        XCTAssertFalse(model.settingsUnread)
        XCTAssertNotNil(model.editor)
        XCTAssertEqual(model.mode, .slim)
    }

    func testTheBackupSheetSaysWhyItCannotBackUp() async throws {
        let target = try addATarget()
        try BackupTargets.update { targets in
            for index in targets.indices { targets[index].isPaused = true }
        }
        let model = BackupSheetModel(container: container, gameName: "Test")

        await model.load()
        XCTAssertFalse(model.locks.canBackUpNow, "\(target.label) is paused")
        XCTAssertEqual(model.locks.footer, BackupSheetLockRules.noLocationLine)
    }

    func testAnExportOfABigGameWithDamagedSettingsStopsAndNamesTheGame() async throws {
        let target = TargetDescriptor(
            id: "damaged-settings-\(UUID().uuidString)", provider: .webdav, label: "Test",
            root: "Empo", sizeThresholdBytes: 0)
        try BackupTargets.add(target)
        try damaged.write(to: intentFile)

        do {
            _ = try await PackageExport.plan(game: container)
            XCTFail("A slim export must not read a damaged file as no marks")
        } catch let unread as PackageExport.SettingsUnread {
            XCTAssertEqual(unread.gameName, BackupGameNames.name(of: container))
        }
    }

    func testADamagedNamespaceListRebuildsTheSnapshotListOfEveryTarget() throws {
        let target = try addATarget()
        let clearList = BackupTargetWaitList(fileName: "namespace-clear.json")
        try damaged.write(to: clearList.fileURL)
        let store = try BackupRoot.openStateStore()
        defer { store.close() }

        try BackupNamespaceMove.clearIfWaiting(targetId: target.id, store: store)

        XCTAssertTrue(
            try BackupTargetWaitList(fileName: "ledger-rebuild.json").ids().contains(target.id))
    }

    func testAModeChoiceOverADamagedSettingsFileIsSavedAndTheOldFileStays() async throws {
        try damaged.write(to: intentFile)

        XCTAssertTrue(try GameBackupSets.setMode(.slim, for: container))

        XCTAssertEqual(try GameBackupIntent.load(from: container.empoStateURL).mode, .slim)
        let resolution = try await GameBackupSets.resolveMode(for: container, targets: [])
        XCTAssertEqual(resolution, .mode(.slim))
        XCTAssertEqual(try damagedCopies(of: intentFile), [damaged])
    }

    func testADamagedSettingsFileAsksTheModeAgainAndStopsOnlyASlimSet() async throws {
        try damaged.write(to: intentFile)
        let lowLimit = BackupTargetThreshold(targetId: "low", displayName: "Low", overrideBytes: 0)

        let small = try await GameBackupSets.resolveMode(for: container, targets: [])
        let big = try await GameBackupSets.resolveMode(for: container, targets: [lowLimit])
        let full = try await GameBackupSets.request(for: container, mode: .full)

        XCTAssertEqual(small, .mode(.full))
        guard case .ask = big else { return XCTFail("A big game must wait for the question, not \(big)") }
        XCTAssertEqual(full.mode, .full)
        do {
            _ = try await GameBackupSets.request(for: container, mode: .slim)
            XCTFail("A slim set must not read a damaged file as no marks")
        } catch {}
        XCTAssertEqual(try Data(contentsOf: intentFile), damaged)
    }

    func testADamagedWaitListMakesEveryTargetWait() throws {
        let target = try addATarget()
        let list = BackupTargetWaitList(fileName: "damaged-wait-\(UUID().uuidString).json")
        try damaged.write(to: list.fileURL)

        XCTAssertTrue(try list.ids().contains(target.id))
        try list.remove(target.id)
        XCTAssertFalse(try list.ids().contains(target.id))
        XCTAssertEqual(try damagedCopies(of: list.fileURL), [damaged])
    }

    func testADamagedWaitListKeepsOneCopyOfTheNewestDamage() throws {
        _ = try addATarget()
        let list = BackupTargetWaitList(fileName: "damaged-wait-\(UUID().uuidString).json")
        let newer = Data("[\"cut".utf8)

        try damaged.write(to: list.fileURL)
        _ = try list.ids()
        try newer.write(to: list.fileURL)
        _ = try list.ids()

        XCTAssertEqual(try damagedCopies(of: list.fileURL), [newer])
    }

    func testADamagedWaitListStaysWhileTheLocationListDoesNotRead() throws {
        let list = BackupTargetWaitList(fileName: "damaged-wait-\(UUID().uuidString).json")
        try damaged.write(to: list.fileURL)
        try damaged.write(to: layout.targetsFile)

        XCTAssertThrowsError(try list.ids())
        XCTAssertEqual(try Data(contentsOf: list.fileURL), damaged)
    }

    func testAClearThatCannotMarkItsRebuildKeepsItsLocationWaiting() throws {
        let target = try addATarget()
        let clearList = BackupTargetWaitList(fileName: "namespace-clear.json")
        try clearList.add([target.id])
        try blockTheRebuildList()

        XCTAssertThrowsError(
            try BackupNamespaceMove.clearIfWaiting(targetId: target.id, store: try BackupStateStore(url: nil))
        )
        XCTAssertTrue(try clearList.ids().contains(target.id))
    }

    func testAnAdoptStopsWhenTheLocationListDoesNotRead() throws {
        _ = try addATarget()
        try damaged.write(to: layout.targetsFile)

        XCTAssertThrowsError(try BackupNamespaceMove.move(to: "adopt-test-\(UUID().uuidString)"))
        XCTAssertEqual(try BackupKeychain.namespaceId(), namespaceBefore)
    }

    func testASplitThatDoesNotMoveClearsItsLocationBeforeItsNextRun() throws {
        let target = try addATarget()
        try damaged.write(to: layout.targetsFile)

        XCTAssertThrowsError(
            try BackupNamespaceMove.afterSplit(to: "split-test-\(UUID().uuidString)", targetId: target.id))

        XCTAssertEqual(try BackupKeychain.namespaceId(), namespaceBefore)
        XCTAssertTrue(try BackupTargetWaitList(fileName: "namespace-clear.json").ids().contains(target.id))
    }

    func testASplitThatCannotMarkItsRebuildStillClearsItsLocationBeforeItsNextRun() throws {
        let target = try addATarget()
        // The move marks only the other locations, so a second one makes it fail.
        _ = try addATarget()
        try blockTheRebuildList()

        XCTAssertThrowsError(
            try BackupNamespaceMove.afterSplit(to: "split-test-\(UUID().uuidString)", targetId: target.id))

        XCTAssertEqual(try BackupKeychain.namespaceId(), namespaceBefore)
        XCTAssertTrue(try BackupTargetWaitList(fileName: "namespace-clear.json").ids().contains(target.id))
    }

    func testAClearMarksTheSnapshotListRebuildOfItsLocation() throws {
        let target = try addATarget()
        try BackupTargetWaitList(fileName: "namespace-clear.json").add([target.id])
        let store = try BackupRoot.openStateStore()
        defer { store.close() }

        try BackupNamespaceMove.clearIfWaiting(targetId: target.id, store: store)

        XCTAssertFalse(try BackupTargetWaitList(fileName: "namespace-clear.json").ids().contains(target.id))
        XCTAssertTrue(try BackupTargetWaitList(fileName: "ledger-rebuild.json").ids().contains(target.id))
    }

    func testALocationAddedAgainRebuildsItsSnapshotList() throws {
        let target = TargetDescriptor(
            id: "damaged-settings-\(UUID().uuidString)", provider: .webdav, label: "Test",
            root: "Empo")

        try BackupTargets.add(target)

        XCTAssertTrue(try BackupTargetWaitList(fileName: "ledger-rebuild.json").ids().contains(target.id))
    }

    func testALocationThatSyncAddsRebuildsItsSnapshotList() throws {
        let target = TargetDescriptor(
            id: "damaged-settings-\(UUID().uuidString)", provider: .webdav, label: "Test",
            root: "Empo")

        SyncLocalValues.applyDescriptors([target.id: target])

        XCTAssertTrue(try BackupTargets.read().contains { $0.id == target.id })
        XCTAssertTrue(try BackupTargetWaitList(fileName: "ledger-rebuild.json").ids().contains(target.id))
    }

    func testAnAdoptRebuildsTheSnapshotListOfEachLocation() throws {
        let target = try addATarget()

        try BackupNamespaceMove.move(to: "adopt-test-\(UUID().uuidString)")

        XCTAssertTrue(try BackupTargetWaitList(fileName: "ledger-rebuild.json").ids().contains(target.id))
    }

    func testAnAdoptWaitsForTheRunningBackup() async throws {
        _ = try addATarget()
        let scheduler = BackupScheduler.shared
        let pass = HeldPass()
        let runnerBefore = scheduler.runner
        scheduler.runner = pass
        defer { scheduler.runner = runnerBefore }
        let run = Task { await scheduler.run(trigger: .manual) }
        await pass.started()
        let adopted = "adopt-test-\(UUID().uuidString)"

        try await BackupNamespaceMove.adopt(adopted)
        _ = await run.value
        await scheduler.runAfterHold?.value

        XCTAssertEqual(pass.namespaceAtEnd, namespaceBefore)
        XCTAssertEqual(try BackupKeychain.namespaceId(), adopted)
    }

    func testARebuildThatWasNotMarkedIsMarkedAtTheNextOpen() throws {
        let target = try addATarget()
        let database = FileManager.default.temporaryDirectory
            .appendingPathComponent("state-\(UUID().uuidString).sqlite")
        defer { BackupStateStore.removeDatabaseFiles(at: database) }
        try blockTheRebuildList()
        (try? BackupRoot.openStateStore(at: database))?.close()
        try FileManager.default.removeItem(at: rebuildList)

        try BackupRoot.openStateStore(at: database).close()

        XCTAssertTrue(try BackupTargetWaitList(fileName: "ledger-rebuild.json").ids().contains(target.id))
    }

    func testAJoinThatCannotRemoveTheOldDocumentKeepsTheOldGroup() throws {
        try removeTheSyncSettings()
        try SyncStore.update { $0.startAGroup() }
        let groupBefore = try SyncStore.state().groupId
        let document = layout.syncDocumentFile
        try Data("old group".utf8).write(to: document)
        // The system refuses to delete or move a locked file.
        try FileManager.default.setAttributes([.immutable: true], ofItemAtPath: document.path)
        defer { try? FileManager.default.setAttributes([.immutable: false], ofItemAtPath: document.path) }

        SyncJoin.switchTheGroup(to: SyncGroup.makeId())

        XCTAssertEqual(try SyncStore.state().groupId, groupBefore)
        XCTAssertEqual(try Data(contentsOf: document), Data("old group".utf8))
    }

    func testAJoinThatIsNotSavedPutsTheOldDocumentBack() throws {
        try removeTheSyncSettings()
        try SyncStore.update { $0.startAGroup() }
        let groupBefore = try SyncStore.state().groupId
        let document = layout.syncDocumentFile
        try Data("old group".utf8).write(to: document)
        let settings = layout.applicationSupport.appendingPathComponent(SyncState.fileName)
        // The system refuses to replace a locked file, so the save fails.
        try FileManager.default.setAttributes([.immutable: true], ofItemAtPath: settings.path)
        defer { try? FileManager.default.setAttributes([.immutable: false], ofItemAtPath: settings.path) }

        SyncJoin.switchTheGroup(to: SyncGroup.makeId())

        XCTAssertEqual(try SyncStore.state().groupId, groupBefore)
        XCTAssertEqual(try Data(contentsOf: document), Data("old group".utf8))
    }

    func testAJoinRemovesTheOldDocument() throws {
        try removeTheSyncSettings()
        try Data("old group".utf8).write(to: layout.syncDocumentFile)
        let group = SyncGroup.makeId()

        SyncJoin.switchTheGroup(to: group)

        XCTAssertEqual(try SyncStore.state().groupId, group)
        XCTAssertFalse(FileManager.default.fileExists(atPath: layout.syncDocumentFile.path))
    }

    func testThePassStopsWhenTheDeviceActorDoesNotRead() throws {
        try removeTheSyncSettings()
        struct Locked: Error {}
        XCTAssertThrowsError(try SyncFileStore(deviceActorId: { throw Locked() }).state())
    }

    /// Runs until a pause cancels it.
    private final class HeldPass: BackupRunning {
        private var didStart = false
        private var startWaiter: CheckedContinuation<Void, Never>?
        private(set) var namespaceAtEnd: String?

        /// Only the first pass holds. The scheduler runs again after the
        /// adopt, and that pass must end before the test does.
        func runBackup(
            scope: BackupScanScope, trigger: BackupTrigger, progress: Progress?
        ) async -> BackupPassResult {
            guard !didStart else { return BackupPassResult(didFinish: true) }
            didStart = true
            startWaiter?.resume()
            startWaiter = nil
            try? await Task.sleep(for: .seconds(600))
            namespaceAtEnd = try? BackupKeychain.namespaceId()
            return BackupPassResult(didFinish: true)
        }

        func started() async {
            guard !didStart else { return }
            await withCheckedContinuation { startWaiter = $0 }
        }
    }

    private let otherDevice = WriterClaim(
        namespaceId: "other", deviceId: "other-device", deviceName: "Other iPad", claimedAt: Date())

    private func runResult(stop: BackupRunStop?) -> BackupRunResult {
        BackupRunResult(runId: "run", namespaceId: "mine", outcome: .failed, stop: stop)
    }

    private func removeTheSyncSettings() throws {
        do {
            try FileManager.default.removeItem(
                at: layout.applicationSupport.appendingPathComponent(SyncState.fileName))
        } catch CocoaError.fileNoSuchFile {}
    }

    private var rebuildList: URL { layout.root.appendingPathComponent("ledger-rebuild.json") }

    /// A folder in place of the file makes every write of the list fail.
    private func blockTheRebuildList() throws {
        try? FileManager.default.removeItem(at: rebuildList)
        try FileManager.default.createDirectory(at: rebuildList, withIntermediateDirectories: true)
    }

    private func addATarget() throws -> TargetDescriptor {
        let target = TargetDescriptor(
            id: "damaged-settings-\(UUID().uuidString)", provider: .webdav, label: "Test",
            root: "Empo")
        try BackupTargets.add(target)
        // The add marks a rebuild, and the tests check for the marks of their own step.
        try? FileManager.default.removeItem(at: rebuildList)
        return target
    }

    private func names(in directory: URL) -> Set<String> {
        Set((try? FileManager.default.contentsOfDirectory(atPath: directory.path)) ?? [])
    }

    private func damagedCopies(of file: URL) throws -> [Data] {
        let prefix = file.deletingPathExtension().lastPathComponent + ".damaged"
        let directory = file.deletingLastPathComponent()
        return try names(in: directory).filter { $0.hasPrefix(prefix) }.sorted().map {
            try Data(contentsOf: directory.appendingPathComponent($0))
        }
    }
}
