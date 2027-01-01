// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Mateo M. Additional terms apply: see ADDITIONAL-TERMS.md.

import AppKit
import XCTest

@testable import Empo

@MainActor
final class SDLControllerFocusInputTests: XCTestCase {
    func testAPressThatEndsWhileTheMainThreadIsBusyStillCounts() async throws {
        SDLControllers.shared.isAppActive = { true }
        defer { SDLControllers.shared.isAppActive = { NSApp.isActive } }
        let pad = SDLVirtualPad(name: "Empo Focus Test", isRecognized: true)
        defer { pad.detach() }
        let focus = ControllerFocus()
        let input = SDLControllerFocusInput(focus: focus)
        input.start()
        try await settle()
        XCTAssertFalse(focus.isActive)

        pad.apply(.buttonA(pressed: true))
        SDL_PumpEvents()
        pad.apply(.buttonA(pressed: false))
        SDL_PumpEvents()
        try await waitUntil { focus.isActive }
        withExtendedLifetime(input) {}
    }
}
