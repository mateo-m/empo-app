// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Mateo M. Additional terms apply: see ADDITIONAL-TERMS.md.

import AppKit
import XCTest

@testable import Empo

/// Answers the controller setup with an SDL virtual pad.
@MainActor
final class ControllerSetupTests: XCTestCase {
    private var pad: SDLVirtualPad!
    private var setup: ControllerSetup!

    override func setUp() async throws {
        SDLControllers.shared.isAppActive = { true }
        pad = SDLVirtualPad(name: "Empo Setup Test \(name)", isRecognized: false)
        setup = ControllerSetup(
            controller: .init(id: pad.id, guid: "0", name: "Empo Setup Test", isRecognized: false))
        setup.start()
        skip(to: "a")
        try await press { .buttonA(pressed: $0) }
        skip(to: "b")
        try await press { .buttonB(pressed: $0) }
        XCTAssertTrue(setup.hasConfirmAndCancel)
    }

    override func tearDown() async throws {
        setup.stop()
        pad.detach()
        SDLControllers.shared.isAppActive = { NSApp.isActive }
    }

    private func skip(to id: String) {
        while let step = setup.step, step.id != id { setup.skip() }
    }

    private func press(_ command: (Bool) -> UITestVirtualController.Command) async throws {
        pad.apply(command(true))
        try await settle()
        pad.apply(command(false))
        try await settle()
    }

    func testAShortPressOfAKnownButtonChangesNothing() async throws {
        let step = setup.stepIndex
        try await press { .buttonA(pressed: $0) }
        try await press { .buttonB(pressed: $0) }
        XCTAssertEqual(setup.stepIndex, step)
        XCTAssertFalse(setup.isFinished)
    }

    func testAHoldOfASkipsOneStep() async throws {
        let step = setup.stepIndex
        pad.apply(.buttonA(pressed: true))
        try await waitUntil { self.setup.stepIndex > step }
        try await Task.sleep(for: .seconds(1))
        XCTAssertEqual(setup.stepIndex, step + 1)
    }

    func testAHoldDoesNotSkipTheStepAfterAClickOnSkip() async throws {
        let step = setup.stepIndex
        pad.apply(.buttonA(pressed: true))
        try await settle()
        setup.skip()
        try await Task.sleep(for: .seconds(1))
        XCTAssertEqual(setup.stepIndex, step + 1)
    }

    func testAHoldThatEndsInAnotherAppDoesNotSkip() async throws {
        let step = setup.stepIndex
        pad.apply(.buttonA(pressed: true))
        try await settle()
        SDLControllers.shared.isAppActive = { false }
        try await Task.sleep(for: .seconds(1))
        XCTAssertEqual(setup.stepIndex, step)
    }

    func testAPressInAnotherAppDoesNotGoOnWithTheHold() async throws {
        let step = setup.stepIndex
        pad.apply(.buttonA(pressed: true))
        try await settle()
        SDLControllers.shared.isAppActive = { false }
        pad.apply(.buttonA(pressed: false))
        try await settle()
        pad.apply(.buttonA(pressed: true))
        try await settle()
        SDLControllers.shared.isAppActive = { true }
        try await Task.sleep(for: .seconds(1))
        XCTAssertEqual(setup.stepIndex, step)
    }

    func testAHoldOfBCancels() async throws {
        pad.apply(.buttonB(pressed: true))
        try await waitUntil { self.setup.isFinished }
    }

    func testAHoldOfAnotherKnownButtonDoesNotSkip() async throws {
        try await press { .buttonX(pressed: $0) }
        let step = setup.stepIndex
        pad.apply(.buttonX(pressed: true))
        try await Task.sleep(for: .seconds(1))
        XCTAssertEqual(setup.stepIndex, step)
        XCTAssertFalse(setup.isFinished)
    }

    func testBCancelsAfterTheLastStep() async throws {
        while setup.step != nil { setup.skip() }
        try await press { .buttonB(pressed: $0) }
        XCTAssertTrue(setup.isFinished)
    }
}
