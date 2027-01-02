// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Mateo M. Additional terms apply: see ADDITIONAL-TERMS.md.

import SwiftUI
import XCTest

@testable import Empo

/// Shows real views on screen for tests that send them controller
/// commands. The views register with `ControllerFocus.shared`, so these
/// tests use it.
@MainActor
class ControllerFocusTestCase: XCTestCase {
    var focus: ControllerFocus { .shared }
    var window: UIWindow!
    private var appWindow: UIWindow?

    override func setUp() async throws {
        let scene = try XCTUnwrap(
            UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        window = UIWindow(windowScene: scene)
        appWindow = focus.window
        focus.window = window
    }

    override func tearDown() async throws {
        window.rootViewController = nil
        window.isHidden = true
        window = nil
        focus.window = appWindow
        focus.deactivate()
    }

    /// Puts `content` on screen with its first control in focus.
    func show(_ content: some View) async throws {
        let before = focus.focusedID
        window.rootViewController = UIHostingController(rootView: content.controllerFocusScope())
        window.makeKeyAndVisible()
        try await waitUntil {
            // The first input only shows the focus, and does nothing before
            // the new content is in front.
            if !focus.isActive { focus.handle(.activate) }
            focus.tick()
            return focus.focusedID != nil && focus.focusedID != before
        }
        // The controls learn that they have the focus in the next body pass.
        try await Task.sleep(for: .milliseconds(50))
    }

    func waitUntil(
        file: StaticString = #filePath, line: UInt = #line, _ condition: () -> Bool
    ) async throws {
        for _ in 0..<100 where !condition() { try await Task.sleep(for: .milliseconds(50)) }
        XCTAssertTrue(condition(), file: file, line: line)
    }
}
