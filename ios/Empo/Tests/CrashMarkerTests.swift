// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Mateo M. Additional terms apply: see ADDITIONAL-TERMS.md.

import UIKit
import XCTest

@testable import Empo

/// The next launch reports "The game crashed." when the session's crash
/// marker is still on disk after a close from the app switcher.
@MainActor
final class CrashMarkerTests: XCTestCase {
    private var container: GameContainer!
    private let appState = AppState.shared

    override func setUp() async throws {
        container = GameContainer(folderName: "crash-marker-\(UUID().uuidString)")
        try container.ensureSubdirs()
        appState.selectedGame = GameEntry(id: "game", container: container, title: "Game", artworkPath: nil)
        // `GameSession.configureEngine` writes the marker at the start.
        CrashTracker().writeMarker(for: container)
        appState.phase = .loading
    }

    override func tearDown() async throws {
        appState.shownError = nil
        appState.engineReady = false
        appState.phase = nil
        appState.selectedGame = nil
        try? FileManager.default.removeItem(at: container.url)
    }

    private var nextLaunchReportsACrash: Bool {
        FileManager.default.fileExists(atPath: container.sessionActiveMarkerURL.path)
    }

    /// The test host opens no core. mkxp waits for its alerts, and
    /// `coordinatorDidReportEngineError` then removes the marker.
    private func showErrorOfACoreThatWaits(_ message: String) {
        appState.coordinatorDidReportEngineError(message)
        appState.clearCrashMarker()
    }

    /// `RootView.dismissErrorAlert`, less the signal to the core.
    private func closeErrorAlert() {
        appState.shownError = nil
        appState.restoreCrashMarker()
    }

    func testStartErrorShownBeforeTheFirstFrameReportsNoCrash() {
        showErrorOfACoreThatWaits("ANGLE: eglInitialize failed")
        closeErrorAlert()

        XCTAssertFalse(nextLaunchReportsACrash)
    }

    func testGameThatRunsOnAfterAStartErrorReportsALaterCrash() {
        showErrorOfACoreThatWaits("Exception: RuntimeError")
        closeErrorAlert()
        appState.coordinatorFrameRendered()

        XCTAssertTrue(nextLaunchReportsACrash)
    }

    func testErrorAfterTheFirstFrameReportsALaterCrash() {
        appState.coordinatorFrameRendered()
        showErrorOfACoreThatWaits("Exception: RuntimeError")
        closeErrorAlert()

        XCTAssertTrue(nextLaunchReportsACrash)
    }

    func testNextLaunchGetsTheDetailAndTheMemoryWarningFromBeforeTheEnd() {
        let tracker = CrashTracker()
        let ruby = GameCrashDetail.RubyVersion(setting: "auto", used: "19")
        tracker.beginSession(
            GameCrashDetail(runner: .gameProcess, ruby: ruby, resources: .read(), memoryWarning: false),
            in: container)
        NotificationCenter.default.post(name: UIApplication.didReceiveMemoryWarningNotification, object: nil)

        let detail = CrashTracker().consumeRecovery()

        XCTAssertEqual(detail?.runner, .gameProcess)
        XCTAssertEqual(detail?.ruby, ruby)
        XCTAssertEqual(detail?.memoryWarning, true)
        XCTAssertNotNil(detail?.resources.freeMemoryMB)
        XCTAssertNotNil(detail?.resources.appMemoryMB)
    }

    func testNextLaunchKnowsWhetherEmpoWasActiveAtTheEnd() {
        let key = DefaultsKey.lastResignActive
        let saved = UserDefaults.standard.object(forKey: key)
        defer { UserDefaults.standard.set(saved, forKey: key) }
        UserDefaults.standard.removeObject(forKey: key)
        let tracker = CrashTracker()
        tracker.beginSession(
            GameCrashDetail(
                runner: .app, ruby: nil, resources: .read(), memoryWarning: false, appActive: true),
            in: container)

        NotificationCenter.default.post(name: UIApplication.willResignActiveNotification, object: nil)
        XCTAssertEqual(CrashTracker().consumeRecovery()?.appActive, false)
        XCTAssertNotNil(UserDefaults.standard.object(forKey: key) as? Date)

        tracker.writeMarker(for: container)
        NotificationCenter.default.post(name: UIApplication.didBecomeActiveNotification, object: nil)
        XCTAssertEqual(CrashTracker().consumeRecovery()?.appActive, true)
    }

    func testMemoryWarningBringsNoDeletedGameFolderBack() throws {
        let tracker = CrashTracker()
        tracker.beginSession(
            GameCrashDetail(runner: .app, ruby: nil, resources: .read(), memoryWarning: false), in: container)
        try FileManager.default.removeItem(at: container.url)

        NotificationCenter.default.post(name: UIApplication.didReceiveMemoryWarningNotification, object: nil)

        XCTAssertFalse(FileManager.default.fileExists(atPath: container.url.path))
    }
}
