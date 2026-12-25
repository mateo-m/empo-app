// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Mateo M. Additional terms apply: see ADDITIONAL-TERMS.md.

import GameProbe
import XCTest

@testable import Empo

/// The answers to the resume question while the catch-up run starts or
/// ends behind the open sheet.
@MainActor
final class BackupResumeAnswerTests: XCTestCase {

    private let scheduler = BackupScheduler.shared
    private let record = BackupIntentRecord(
        targetId: "resume-answer", gameKey: "game-a",
        work: .run(uploadedBytes: 200, remainingBytes: 100), createdAt: Date())
    private let workFolders = [BackupRoot.layout.staging, BackupRoot.layout.outbox]
    private let aside = FileManager.default.temporaryDirectory
        .appendingPathComponent("resume-answer-\(UUID().uuidString)")
    private var runnerBefore: (any BackupRunning)!
    private var recordBefore: BackupIntentRecord?

    // Stop empties both folders, so what they held waits elsewhere.
    override func setUp() async throws {
        try await super.setUp()
        XCTAssertTrue(BackupRoot.prepare())
        runnerBefore = scheduler.runner
        recordBefore = try storedRecord()
        try FileManager.default.createDirectory(at: aside, withIntermediateDirectories: true)
        for folder in workFolders {
            try FileManager.default.moveItem(at: folder, to: asideCopy(of: folder))
        }
        XCTAssertTrue(BackupRoot.prepare())
        try setTheStoredRecord(nil)
    }

    override func tearDown() async throws {
        scheduler.runner = runnerBefore
        try setTheStoredRecord(recordBefore)
        for folder in workFolders {
            try FileManager.default.removeItem(at: folder)
            try FileManager.default.moveItem(at: asideCopy(of: folder), to: folder)
        }
        try FileManager.default.removeItem(at: aside)
        try await super.tearDown()
    }

    private func asideCopy(of folder: URL) -> URL {
        aside.appendingPathComponent(folder.lastPathComponent)
    }

    // The Simulator has no BGTaskScheduler, so the pass starts at once. On
    // a device the system picks the time.
    #if targetEnvironment(simulator)
    func testResumeStartsABackupAfterTheRecordIsGone() async {
        let started = expectation(description: "a pass starts")
        let runner = ScriptedRunner { started.fulfill() }
        scheduler.runner = runner

        scheduler.answerResume(.resume, record: record, gameName: "Ib")

        await fulfillment(of: [started], timeout: 5)
        XCTAssertEqual(runner.scopes, [.oneGame(gameKey: "game-a")])
    }
    #endif

    func testStopEndsTheRunBeforeItDeletesTheStagedFiles() async throws {
        try setTheStoredRecord(record)
        let staged = BackupRoot.layout.staging.appendingPathComponent("resume-answer")
        try Data("save".utf8).write(to: staged)
        let exists = { FileManager.default.fileExists(atPath: staged.path) }
        let started = expectation(description: "a pass starts")
        var foundTheFileAtTheEnd = false
        let runner = ScriptedRunner {
            started.fulfill()
            try? await Task.sleep(for: .seconds(600))
            foundTheFileAtTheEnd = exists()
        }
        scheduler.runner = runner
        Task { await scheduler.run(trigger: .foreground) }
        await fulfillment(of: [started], timeout: 5)

        scheduler.answerResume(.stop, record: record, gameName: "Ib")

        let deleted = expectation(for: NSPredicate { _, _ in !exists() }, evaluatedWith: nil)
        await fulfillment(of: [deleted], timeout: 5)
        await scheduler.runAfterHold?.value
        XCTAssertTrue(foundTheFileAtTheEnd)
        XCTAssertNil(try storedRecord())
        XCTAssertEqual(runner.scopes.count, 1)
    }

    private func setTheStoredRecord(_ record: BackupIntentRecord?) throws {
        let store = try BackupRoot.openStateStore()
        defer { store.close() }
        if let record {
            try store.saveIntent(record)
        } else {
            try store.clearIntent(kind: .interruptedRun)
        }
    }

    private func storedRecord() throws -> BackupIntentRecord? {
        let store = try BackupRoot.openStateStore()
        defer { store.close() }
        return try store.intent(kind: .interruptedRun)
    }
}

/// Runs `script` as each pass.
@MainActor
private final class ScriptedRunner: BackupRunning {
    private let script: () async -> Void
    private(set) var scopes: [BackupScanScope] = []

    init(_ script: @escaping () async -> Void) { self.script = script }

    func runBackup(
        scope: BackupScanScope, trigger: BackupTrigger, progress: Progress?
    ) async -> BackupPassResult {
        scopes.append(scope)
        await script()
        return BackupPassResult(didFinish: true)
    }
}
