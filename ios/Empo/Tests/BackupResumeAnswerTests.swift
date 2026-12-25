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
    private var runnerBefore: (any BackupRunning)!

    override func setUp() async throws {
        try await super.setUp()
        XCTAssertTrue(BackupRoot.prepare())
        runnerBefore = scheduler.runner
        try setTheStoredRecord(nil)
    }

    override func tearDown() async throws {
        scheduler.runner = runnerBefore
        try setTheStoredRecord(nil)
        try await super.tearDown()
    }

    func testResumeStartsABackupAfterTheRecordIsGone() async {
        let pass = RecordedPass()
        scheduler.runner = pass

        scheduler.answerResume(.resume, record: record, gameName: "Ib")

        let scope = await pass.nextScope()
        XCTAssertEqual(scope, .oneGame(gameKey: "game-a"))
    }

    func testStopEndsTheRunBeforeItDeletesTheStagedFiles() async throws {
        try setTheStoredRecord(record)
        let staged = BackupRoot.layout.staging.appendingPathComponent("resume-answer")
        try Data("save".utf8).write(to: staged)
        let pass = PassThatReads(staged)
        scheduler.runner = pass
        let run = Task { await scheduler.run(trigger: .foreground) }
        await pass.started()

        scheduler.answerResume(.stop, record: record, gameName: "Ib")
        _ = await run.value

        XCTAssertTrue(pass.foundTheFileAtTheEnd)
        while FileManager.default.fileExists(atPath: staged.path) { await Task.yield() }
        XCTAssertNil(try storedRecord())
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

@MainActor
private final class RecordedPass: BackupRunning {
    private let scopes = AsyncStream.makeStream(of: BackupScanScope.self)

    func runBackup(
        scope: BackupScanScope, trigger: BackupTrigger, progress: Progress?
    ) async -> BackupPassResult {
        scopes.continuation.yield(scope)
        return BackupPassResult(didFinish: true)
    }

    func nextScope() async -> BackupScanScope? {
        for await scope in scopes.stream { return scope }
        return nil
    }
}

@MainActor
private final class PassThatReads: BackupRunning {
    private let file: URL
    private let start = AsyncStream.makeStream(of: Void.self)
    private(set) var foundTheFileAtTheEnd = false

    init(_ file: URL) { self.file = file }

    func runBackup(
        scope: BackupScanScope, trigger: BackupTrigger, progress: Progress?
    ) async -> BackupPassResult {
        start.continuation.yield()
        try? await Task.sleep(for: .seconds(600))
        foundTheFileAtTheEnd = FileManager.default.fileExists(atPath: file.path)
        return BackupPassResult()
    }

    func started() async {
        for await _ in start.stream { return }
    }
}
