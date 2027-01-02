// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Mateo M. Additional terms apply: see ADDITIONAL-TERMS.md.

import AppKit
import XCTest

@testable import Empo

@MainActor
final class ControllerFocusAppKitTests: XCTestCase {
    private final class FocusableView: NSView {
        override var acceptsFirstResponder: Bool { true }
    }

    private let window = NSWindow(
        contentRect: CGRect(x: 0, y: 0, width: 200, height: 100), styleMask: [.titled],
        backing: .buffered, defer: true)

    func testTheCursorLeavesATextField() {
        let field = NSTextField(frame: CGRect(x: 0, y: 0, width: 100, height: 20))
        window.contentView?.addSubview(field)
        window.makeFirstResponder(field)
        XCTAssertTrue(window.firstResponder is NSText)
        ControllerFocusPlatform.closeSystemKeyboard(in: window)
        XCTAssertIdentical(window.firstResponder, window)
    }

    func testAViewThatIsNoTextFieldKeepsTheKeyboard() {
        let view = FocusableView()
        window.contentView?.addSubview(view)
        window.makeFirstResponder(view)
        ControllerFocusPlatform.closeSystemKeyboard(in: window)
        XCTAssertIdentical(window.firstResponder, view)
    }
}
