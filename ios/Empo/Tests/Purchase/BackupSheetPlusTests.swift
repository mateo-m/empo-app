// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Mateo M. Additional terms apply: see ADDITIONAL-TERMS.md.

import GameProbe
import StoreKitTest
import SwiftUI
import XCTest

@testable import Empo

@MainActor
final class BackupSheetPlusTests: XCTestCase {

    private var session: SKTestSession!
    private var window: UIWindow!
    private var container: GameContainer!
    private var targetsBefore: Data?
    private let target = TargetDescriptor(
        id: "backup-sheet-\(UUID().uuidString)", provider: .webdav, label: "Test",
        accountHint: "test", root: "Empo")

    override func setUp() async throws {
        session = try SKTestSession(configurationFileNamed: "Empo")
        session.resetToDefaultState()
        session.clearTransactions()
        session.disableDialogs = true
        await PlusStore.shared.refresh()

        XCTAssertTrue(BackupRoot.prepare())
        targetsBefore = try? Data(contentsOf: BackupRoot.layout.targetsFile)
        container = GameContainer(folderName: "backup-sheet-\(UUID().uuidString)")
        try FileManager.default.createDirectory(
            at: container.empoStateURL, withIntermediateDirectories: true)
        try BackupTargets.add(target)
        let address = try XCTUnwrap(URL(string: "https://backup.invalid"))
        try WebDAVGate.shared.connect(
            WebDAVConnection(server: WebDAVServer(address: address, username: "test"), password: "test"),
            targetId: target.id)
        let scene = try XCTUnwrap(
            UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        window = UIWindow(windowScene: scene)
    }

    override func tearDown() async throws {
        window.rootViewController = nil
        window.isHidden = true
        BackupTargets.forget(targetId: target.id)
        try? BackupKeychain.removeSecret(targetId: target.id)
        let targetsFile = BackupRoot.layout.targetsFile
        if let targetsBefore {
            try? targetsBefore.write(to: targetsFile, options: .atomic)
        } else {
            try? FileManager.default.removeItem(at: targetsFile)
        }
        try? FileManager.default.removeItem(at: container.url)
        session.clearTransactions()
        await PlusStore.shared.refresh()
    }

    func testTheOpenSheetFollowsPlusAndTheLocations() async throws {
        XCTAssertFalse(EmpoPlus.shared.hasPlus)
        let model = BackupSheetModel(container: container, gameName: "Test")
        window.rootViewController = UIHostingController(rootView: BackupSheet(model: model))
        window.makeKeyAndVisible()
        // The files are read last, so the sheet has nothing left to read.
        try await waitUntil { model.editor != nil }
        XCTAssertFalse(model.locks.canBackUpNow)

        await PlusStore.shared.loadProduct()
        try await PlusStore.shared.purchase()
        try await waitUntil { model.locks.canBackUpNow }

        try BackupTargets.update { targets in
            for index in targets.indices { targets[index].isPaused = true }
        }
        NotificationCenter.default.post(
            name: UIApplication.didBecomeActiveNotification, object: UIApplication.shared)
        try await waitUntil { !model.locks.canBackUpNow }
    }

    private func waitUntil(
        file: StaticString = #filePath, line: UInt = #line, _ condition: () -> Bool
    ) async throws {
        for _ in 0..<100 where !condition() { try await Task.sleep(for: .milliseconds(50)) }
        XCTAssertTrue(condition(), file: file, line: line)
    }
}
