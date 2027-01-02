// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Mateo M. Additional terms apply: see ADDITIONAL-TERMS.md.

import AppKit
import GameProbe
import XCTest

@testable import Empo

/// Drives `ControllerInputManager` on the Mac with SDL virtual pads.
/// SDL makes the GUID of a virtual pad from its name, so each test
/// gives its pad a name of its own. A mapping that one test adds then
/// does not apply to the pad of another test.
@MainActor
final class SDLControllerReaderTests: XCTestCase {
    private var manager: ControllerInputManager!
    private var actions: [String] = []
    private var connections = 0
    private var pad: SDLVirtualPad?
    private var isAppActive = true

    override func setUp() async throws {
        isAppActive = true
        SDLControllers.shared.isAppActive = { [unowned self] in isAppActive }
        actions = []
        connections = 0
        manager = ControllerInputManager(keys: HeldKeys(send: { _, _ in }))
        manager.actionHandler = { [unowned self] name, pressed in
            actions.append("\(name) \(pressed ? "down" : "up")")
            return true
        }
        manager.connectionHandler = { [unowned self] in connections += 1 }
        manager.updateResolvedMap([
            "a": .action("confirm"), "+leftx": .action("right"), "-lefty": .action("up"),
        ])
        // The pad comes first. The manager then reads only test pads.
        pad = SDLVirtualPad(name: "Empo Reader Test \(name)", isRecognized: true)
        manager.start()
        try await waitUntil { self.connections == 1 }
    }

    override func tearDown() async throws {
        pad?.detach()
        manager.stop()
        manager = nil
        SDLControllers.shared.isAppActive = { NSApp.isActive }
    }

    private func becomeActive() {
        isAppActive = true
        NotificationCenter.default.post(name: NSApplication.didBecomeActiveNotification, object: NSApp)
    }

    /// SDL's state of a pad is newer than its events for a moment. The
    /// menu can read the state in that moment, so this tries many times.
    func testAPressThatClosesAMenuDoesNotReachTheGame() async throws {
        let focus = ControllerFocus()
        let input = SDLControllerFocusInput(focus: focus)
        input.start()
        for _ in 0..<30 {
            focus.deactivate()
            manager.suppressInjection = true
            withObservationTracking {
                _ = focus.isActive
            } onChange: { [manager] in
                MainActor.assumeIsolated { manager?.suppressInjection = false }
            }
            pad?.apply(.buttonA(pressed: true))
            try await waitUntil { focus.isActive }
            pad?.apply(.buttonA(pressed: false))
            try await Task.sleep(for: .milliseconds(40))
        }
        XCTAssertEqual(actions, [])
        withExtendedLifetime(input) {}
    }

    func testPressAndReleaseInOnePumpGiveBothEdges() async throws {
        pad?.apply(.buttonA(pressed: true))
        pad?.apply(.buttonA(pressed: false))
        try await waitUntil { self.actions.count == 2 }
        XCTAssertEqual(actions, ["confirm down", "confirm up"])
    }

    func testQuickStickTapGivesBothEdges() async throws {
        pad?.apply(.leftStick(x: 1, y: 0))
        pad?.apply(.leftStick(x: 0, y: 0))
        try await waitUntil { self.actions.count == 2 }
        XCTAssertEqual(actions, ["right down", "right up"])
    }

    func testStickUpIsUp() async throws {
        pad?.apply(.leftStick(x: 0, y: 1))
        try await waitUntil { self.actions.count == 1 }
        pad?.apply(.leftStick(x: 0, y: 0))
        try await waitUntil { self.actions.count == 2 }
        XCTAssertEqual(actions, ["up down", "up up"])
    }

    func testDiagonalReadsBothAxesOfOneReport() async throws {
        pad?.apply(.leftStick(x: 1, y: 0))
        pad?.apply(.leftStick(x: 0.7, y: 0.7))
        pad?.apply(.leftStick(x: 0, y: 0))
        try await waitUntil { self.actions.count == 4 }
        XCTAssertEqual(actions, ["right down", "up down", "right up", "up up"])
    }

    func testAButtonHeldSinceBeforeTheSessionReachesTheGameOnlyOnItsNextPress() async throws {
        pad?.apply(.buttonA(pressed: true))
        try await waitUntil { self.actions.count == 1 }
        manager.stop()
        actions = []

        manager.start()
        pad?.apply(.buttonA(pressed: false))
        pad?.apply(.leftStick(x: 1, y: 0))
        pad?.apply(.buttonA(pressed: true))
        try await waitUntil { self.actions.contains("right down") && self.actions.last == "confirm down" }
        XCTAssertEqual(actions, ["right down", "confirm down"])
    }

    func testDisconnectReleasesTheHeldStick() async throws {
        pad?.apply(.leftStick(x: 1, y: 0))
        try await waitUntil { self.actions.count == 1 }
        pad?.detach()
        pad = nil
        try await waitUntil { self.actions.count == 2 }
        XCTAssertEqual(actions, ["right down", "right up"])
    }

    func testRemapThatDropsTheStickReleasesIt() async throws {
        let pad = try XCTUnwrap(pad)
        pad.apply(.leftStick(x: 1, y: 0))
        try await waitUntil { self.actions.count == 1 }
        SDLControllers.shared.add(mappings: [
            "\(SDLControllers.guid(of: pad.id)),Empo Reader Test,a:b0,platform:Mac OS X,"
        ])
        try await waitUntil { self.actions.count == 2 }
        XCTAssertEqual(actions, ["right down", "right up"])
    }

    func testPressInTheBackgroundWaitsForTheApp() async throws {
        isAppActive = false
        pad?.apply(.buttonA(pressed: true))
        try await settle()
        XCTAssertEqual(actions, [])
        becomeActive()
        try await waitUntil { self.actions.count == 1 }
        XCTAssertEqual(actions, ["confirm down"])
    }

    func testReleaseInTheBackgroundReachesTheAppLater() async throws {
        pad?.apply(.leftStick(x: 0, y: 1))
        try await waitUntil { self.actions.count == 1 }
        isAppActive = false
        pad?.apply(.leftStick(x: 0, y: 0))
        try await settle()
        XCTAssertEqual(actions, ["up down"])
        becomeActive()
        try await waitUntil { self.actions.count == 2 }
        XCTAssertEqual(actions, ["up down", "up up"])
    }

    func testOtherPadsStayHiddenWhileATestPadIsAttached() async throws {
        // A plain SDL virtual joystick stands in for a physical pad.
        var desc = SDL_VirtualJoystickDesc()
        desc.version = UInt32(MemoryLayout<SDL_VirtualJoystickDesc>.size)
        desc.type = UInt16(SDL_JOYSTICK_TYPE_GAMEPAD.rawValue)
        desc.nbuttons = UInt16(SDL_GAMEPAD_BUTTON_COUNT.rawValue)
        let other = "Empo Reader Test Other Pad".withCString { name in
            desc.name = name
            return SDL_AttachVirtualJoystick(&desc)
        }
        defer { SDL_DetachVirtualJoystick(other) }
        manager.stop()
        manager.start()
        try await settle()
        XCTAssertEqual(connections, 2)
    }
}
