// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Mateo M. Additional terms apply: see ADDITIONAL-TERMS.md.

import AppKit
import SwiftUI
import XCTest

@testable import Empo

/// A press on a controller is not an AppKit event, so these tests send
/// none. `runModal` must return without one.
@MainActor
final class DialogWindowTests: XCTestCase {
    private var events: [String] = []
    private var window: NSWindow?

    override func setUp() async throws {
        let focus = ControllerFocus.shared
        addTeardownBlock { @MainActor in
            focus.deactivate()
            focus.window = nil
        }
    }

    func testAAnswersOnceAfterTheWindowClosed() async throws {
        try await open()
        try await waitUntil { ControllerFocus.shared.focusedID != nil }
        ControllerFocus.shared.handle(.activate)
        try await waitUntil { self.events.contains("returned") }
        try await settle()
        XCTAssertEqual(events, ["Continue", "returned"])
    }

    func testBClosesTheWindowWithoutAnAnswer() async throws {
        try await open()
        ControllerFocus.shared.handle(.back)
        try await waitUntil { self.events.contains("returned") }
        try await settle()
        XCTAssertEqual(events, ["returned"])
        XCTAssertEqual(window?.isVisible, false)
    }

    private func open() async throws {
        // XCTest runs the teardown after the loop returns, so the loop of a
        // test that failed has to end from inside.
        let limit = Timer(timeInterval: 5, repeats: false) { _ in
            MainActor.assumeIsolated {
                NSApp.stopModal()
                let wake = NSEvent.otherEvent(
                    with: .applicationDefined, location: .zero, modifierFlags: [], timestamp: 0,
                    windowNumber: 0, context: nil, subtype: 0, data1: 0, data2: 0)
                if let wake { NSApp.postEvent(wake, atStart: true) }
            }
        }
        RunLoop.main.add(limit, forMode: .common)
        addTeardownBlock { @MainActor in limit.invalidate() }
        RunLoop.main.perform {
            MainActor.assumeIsolated {
                EmpoDialog("Question" as String, emblem: "power") {
                    Button("Cancel", role: .cancel) { self.answer("Cancel") }
                    Button("Continue") { self.answer("Continue") }
                }.runModal()
                self.events.append("returned")
            }
        }
        try await waitUntil { NSApp.modalWindow?.isVisible == true }
        window = NSApp.modalWindow
        let focus = ControllerFocus.shared
        focus.window = window
        focus.activate()
        let frames = Timer(timeInterval: 1.0 / 60, repeats: true) { _ in
            MainActor.assumeIsolated { focus.tick() }
        }
        RunLoop.main.add(frames, forMode: .common)
        addTeardownBlock { @MainActor in frames.invalidate() }
    }

    private func answer(_ title: String) {
        XCTAssertNil(NSApp.modalWindow)
        XCTAssertEqual(window?.isVisible, false)
        events.append(title)
    }
}
