// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Mateo M. Additional terms apply: see ADDITIONAL-TERMS.md.

import Sentry
import XCTest

@testable import Empo

final class ErrorReportsBeforeSendTests: XCTestCase {

    /// The event that the Sentry SDK makes from a MetricKit crash
    /// report (SentryMXManager.captureEvent): one frame for each binary
    /// in the call stack, and one image for each binary that has a UUID.
    /// A nil binary has a UUID and no name.
    private func metricKitCrash(binaries: [String?], binariesWithoutUUID: [String?] = []) -> Event {
        let event = metricKitCrash(threads: [binaries + binariesWithoutUUID])
        event.debugMeta = binaries.map(image)
        return event
    }

    /// A crash report with these call stacks, in which each named binary
    /// has a UUID. A nil binary is a frame that has no name and no UUID.
    private func metricKitCrash(threads: [[String?]]) -> Event {
        let event = Event(level: .error)
        let mechanism = Mechanism(type: "MXCrashDiagnostic")
        mechanism.handled = false
        mechanism.synthetic = true
        let exception = Exception(value: "MachException Type:1 Code:1 Signal:11", type: "MXCrashDiagnostic")
        exception.mechanism = mechanism
        event.exceptions = [exception]
        var named: [String] = []
        for binary in threads.joined().compactMap({ $0 }) where !named.contains(binary) {
            named.append(binary)
        }
        event.debugMeta = named.map(image)
        event.threads = threads.enumerated().map { index, binaries in
            let thread = SentryThread(threadId: NSNumber(value: index))
            thread.crashed = NSNumber(value: index == 0)
            thread.stacktrace = SentryStacktrace(
                frames: binaries.map { binary in
                    let frame = Frame()
                    frame.package = binary
                    return frame
                },
                registers: [:])
            return thread
        }
        return event
    }

    private func image(_ binary: String?) -> DebugMeta {
        let image = DebugMeta()
        image.type = "macho"
        image.debugID = UUID().uuidString
        image.codeFile = binary
        return image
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

    // EMPO-APP-AG: LiveContainer ran Husk, and Empo sent its crash. The
    // first two call stacks of the report. Sentry marks a frame in app
    // only when it has no name, and those frames are in no image.
    func testDropsTheCrashOfAnotherAppWithFramesThatHaveNoBinary() {
        let qemu = "libqemu-aarch64-softmmu.dylib"
        let event = metricKitCrash(threads: [
            [
                "libsystem_kernel.dylib", "libsystem_pthread.dylib", "Husk", nil, "Husk", "Husk", "Husk",
                "Husk",
                "UIKitCore", "UIKitCore", "UIKitCore", "CoreAutoLayout", "UIKitCore", "UIKitCore", "SwiftUI",
                "SwiftUI", "SwiftUICore", "SwiftUICore", "SwiftUICore", "SwiftUICore", "SwiftUICore",
                "SwiftUICore", "SwiftUICore", "SwiftUICore", "SwiftUICore", "UIKitCore", "UIKitCore",
                "UIKitCore",
                "UIKitCore", "UIKitCore", "SwiftUICore", "SwiftUICore", "SwiftUICore", "SwiftUICore",
                "UIKitCore",
                "SwiftUI", "SwiftUI", "UIKitCore", "UIKitCore", "UIKitCore", "QuartzCore", "QuartzCore",
                "QuartzCore", "QuartzCore", "QuartzCore", "QuartzCore", "QuartzCore", "UIKitCore",
                "UIKitCore",
                "UIKitCore", "UIKitCore", "UpdateCycle", "CoreFoundation", "CoreFoundation", "CoreFoundation",
                "CoreFoundation", "CoreFoundation", "GraphicsServices", "UIKitCore", "SwiftUI", "SwiftUI",
                "SwiftUI",
                "Husk", "LiveContainerShared", "LiveContainerShared", "dyld",
            ],
            [
                "libsystem_kernel.dylib", "libsystem_pthread.dylib", qemu, qemu, qemu,
                "libsystem_pthread.dylib",
                "libsystem_pthread.dylib",
            ],
        ])
        XCTAssertNil(ErrorReports.beforeSend(event))
    }

    func testKeepsACrashOfEmpoInLiveContainerWithAFrameThatHasNoBinary() {
        let event = metricKitCrash(threads: [[nil, "MkxpCore", "Empo", "LiveContainerShared", "dyld"]])
        XCTAssertNotNil(ErrorReports.beforeSend(event))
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

    func testKeepsACrashWithNoBinaries() {
        XCTAssertNotNil(ErrorReports.beforeSend(metricKitCrash(binaries: [])))
    }

    func testKeepsAGameError() {
        let event = Event(level: .error)
        event.message = SentryMessage(formatted: "Script 'Main' line 1: NameError occurred.")
        XCTAssertNotNil(ErrorReports.beforeSend(event))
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
