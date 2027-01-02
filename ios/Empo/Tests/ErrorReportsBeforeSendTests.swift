// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Mateo M. Additional terms apply: see ADDITIONAL-TERMS.md.

import Sentry
import XCTest

@testable import Empo

final class ErrorReportsBeforeSendTests: XCTestCase {

    /// The event that the Sentry SDK makes from a MetricKit crash
    /// report (SentryMXManager.captureEvent): one frame for each binary
    /// in the call stack, and one image for each binary that has a UUID.
    private func metricKitCrash(binaries: [String?], binariesWithoutUUID: [String?] = []) -> Event {
        let event = Event(level: .error)
        let mechanism = Mechanism(type: "MXCrashDiagnostic")
        mechanism.handled = false
        mechanism.synthetic = true
        let exception = Exception(value: "MachException Type:1 Code:1 Signal:11", type: "MXCrashDiagnostic")
        exception.mechanism = mechanism
        event.exceptions = [exception]
        event.debugMeta = binaries.map { binary in
            let image = DebugMeta()
            image.type = "macho"
            image.debugID = UUID().uuidString
            image.codeFile = binary
            return image
        }
        let thread = SentryThread(threadId: 0)
        thread.crashed = true
        thread.stacktrace = SentryStacktrace(
            frames: (binaries + binariesWithoutUUID).map { binary in
                let frame = Frame()
                frame.package = binary
                return frame
            },
            registers: [:])
        event.threads = [thread]
        return event
    }

    // EMPO-APP-3D: LiveContainer ran Bloons TD 5 HD, and Empo sent its
    // crash as an Empo crash.
    func testDropsTheCrashOfAnotherAppInLiveContainer() {
        let event = metricKitCrash(binaries: [
            "Bloons TD 5 HD", "UIKitCore", "FrontBoardServices", "libdispatch.dylib", "BoardServices",
            "CoreFoundation", "GraphicsServices", "LiveContainerShared", "dyld",
        ])
        XCTAssertNil(ErrorReports.beforeSend(event))
    }

    func testKeepsACrashOfEmpo() {
        let event = metricKitCrash(binaries: ["MkxpCore", "UIKitCore", "Empo", "dyld"])
        XCTAssertNotNil(ErrorReports.beforeSend(event))
    }

    func testKeepsACrashOfEmpoInLiveContainer() {
        let event = metricKitCrash(binaries: [
            "MkxpCore", "UIKitCore", "Empo", "LiveContainerShared", "dyld",
        ])
        XCTAssertNotNil(ErrorReports.beforeSend(event))
    }

    func testKeepsACrashOfTheGameProcess() {
        let event = metricKitCrash(binaries: ["MkxpCore", "GameProcess", "dyld"])
        XCTAssertNotNil(ErrorReports.beforeSend(event))
    }

    func testKeepsACrashWithAnUnnamedBinary() {
        let event = metricKitCrash(binaries: [nil, "UIKitCore", "LiveContainerShared", "dyld"])
        XCTAssertNotNil(ErrorReports.beforeSend(event))
    }

    func testKeepsACrashOfEmpoWithoutAUUID() {
        let event = metricKitCrash(
            binaries: ["UIKitCore", "LiveContainerShared", "dyld"], binariesWithoutUUID: ["Empo"])
        XCTAssertNotNil(ErrorReports.beforeSend(event))
    }

    // EMPO-APP-AG: LiveContainer ran Husk, and Empo sent its crash.
    func testDropsTheCrashOfAnotherAppWithAFrameThatHasNoBinary() {
        let event = metricKitCrash(
            binaries: ["libsystem_kernel.dylib", "Husk", "UIKitCore", "LiveContainerShared", "dyld"],
            binariesWithoutUUID: [nil])
        XCTAssertNil(ErrorReports.beforeSend(event))
    }

    func testKeepsACrashOfEmpoWithAFrameThatHasNoBinary() {
        let event = metricKitCrash(
            binaries: ["MkxpCore", "Empo", "LiveContainerShared", "dyld"], binariesWithoutUUID: [nil])
        XCTAssertNotNil(ErrorReports.beforeSend(event))
    }

    private func imageWithTheZeroUUID() -> DebugMeta {
        let image = DebugMeta()
        image.type = "macho"
        image.debugID = "00000000-0000-0000-0000-000000000000"
        return image
    }

    // EMPO-APP-9: LiveContainer ran Nami, and Empo sent its crash.
    // MetricKit gave a frame no name and a UUID of zeros, and the SDK
    // made an image with no name of it.
    func testDropsTheCrashOfAnotherAppWithAnImageThatHasTheZeroUUID() {
        let event = metricKitCrash(
            binaries: ["libsystem_kernel.dylib", "Nami", "UIKitCore", "LiveContainerShared", "dyld"],
            binariesWithoutUUID: [nil])
        event.debugMeta?.append(imageWithTheZeroUUID())
        XCTAssertNil(ErrorReports.beforeSend(event))
    }

    func testKeepsACrashOfEmpoWithAnImageThatHasTheZeroUUID() {
        let event = metricKitCrash(
            binaries: ["MkxpCore", "Empo", "LiveContainerShared", "dyld"], binariesWithoutUUID: [nil])
        event.debugMeta?.append(imageWithTheZeroUUID())
        XCTAssertNotNil(ErrorReports.beforeSend(event))
    }

    func testKeepsACrashWithNoBinaries() {
        XCTAssertNotNil(ErrorReports.beforeSend(metricKitCrash(binaries: [])))
    }

    func testKeepsAGameError() {
        let event = Event(level: .error)
        event.message = SentryMessage(formatted: "Script 'Main' line 1: NameError occurred.")
        XCTAssertNotNil(ErrorReports.beforeSend(event))
    }

    private func freeze(level: SentryLevel) -> Event {
        let event = Event(level: level)
        let exception = Exception(value: "App hanging.", type: "App Hang Fully Blocked")
        exception.mechanism = Mechanism(type: "AppHang")
        event.exceptions = [exception]
        return event
    }

    func testKeepsOnlyAFreezeThatEmpoEndedIn() {
        XCTAssertNotNil(ErrorReports.beforeSend(freeze(level: .fatal)))
        XCTAssertNil(ErrorReports.beforeSend(freeze(level: .error)))
    }

    func testDropsAFreezeThatEndedBeforeThePlayerLeft() {
        let event = freeze(level: .fatal)
        event.timestamp = Date(timeIntervalSince1970: 1000)
        XCTAssertNil(ErrorReports.beforeSend(event, leftAt: Date(timeIntervalSince1970: 1001)))
        XCTAssertNotNil(ErrorReports.beforeSend(event, leftAt: Date(timeIntervalSince1970: 999)))
    }

    func testDropsTheBundleID() {
        let event = Event(level: .error)
        event.context = ["app": ["app_identifier": "com.player.empo", "app_name": "Empo"]]
        let app = ErrorReports.beforeSend(event)?.context?["app"]
        XCTAssertNil(app?["app_identifier"])
        XCTAssertNotNil(app?["app_name"])
    }

    func testAFreezeHoldsNoInstallPathAndNoThreadName() {
        let folder = "/private/var/containers/Bundle/Application/3F2504E0/Empo.app"
        func stack() -> SentryStacktrace {
            let frame = Frame()
            frame.package = "\(folder)/Empo"
            return SentryStacktrace(frames: [frame], registers: [:])
        }
        let event = freeze(level: .fatal)
        event.exceptions?.first?.stacktrace = stack()
        let thread = SentryThread(threadId: 1)
        thread.name = "Scene_Map.rb:12"
        thread.stacktrace = stack()
        event.threads = [thread]
        let image = DebugMeta()
        image.codeFile = "\(folder)/Frameworks/MkxpCore.framework/MkxpCore"
        event.debugMeta = [image]

        let sent = ErrorReports.beforeSend(event)
        XCTAssertEqual(sent?.exceptions?.first?.stacktrace?.frames.first?.package, "Empo")
        XCTAssertEqual(sent?.threads?.first?.stacktrace?.frames.first?.package, "Empo")
        XCTAssertNil(sent?.threads?.first?.name)
        XCTAssertEqual(sent?.debugMeta?.first?.codeFile, "MkxpCore")
    }

    func testDropsTheInstallIDOfALog() {
        let log = SentryLog(
            level: .warn, body: "The game ended while Empo was in the background.",
            attributes: ["user.id": .init(string: "install"), "runner": .init(string: "process")])
        let sent = ErrorReports.beforeSendLog(log)
        XCTAssertNil(sent?.attributes["user.id"])
        XCTAssertNotNil(sent?.attributes["runner"])
    }
}
