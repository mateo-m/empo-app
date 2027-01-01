// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Mateo M. Additional terms apply: see ADDITIONAL-TERMS.md.

import AppKit
import SwiftUI
import XCTest

@testable import Empo

@MainActor
final class DialogKeysTests: XCTestCase {
    private static let escape = "\u{1b}"
    private static let returnKey = "\r"

    private var pressed: [String] = []
    private var closed = 0

    func testEscTakesCancelAndReturnTakesTheAction() async throws {
        let answers = Group {
            Button("Cancel", role: .cancel) { self.pressed.append("Cancel") }
            Button("Continue") { self.pressed.append("Continue") }
        }
        try await press(Self.escape, in: answers)
        try await press(Self.returnKey, in: answers)
        XCTAssertEqual(pressed, ["Cancel", "Continue"])
    }

    func testBothKeysCloseANotice() async throws {
        let answer = Button("Got it") { self.pressed.append("Got it") }
        try await press(Self.escape, in: answer)
        try await press(Self.returnKey, in: answer)
        XCTAssertEqual(pressed, ["Got it", "Got it"])
    }

    func testEscLeavesAQuestionWithoutCancelUnanswered() async throws {
        try await press(
            Self.escape,
            in: Group {
                Button("Start fresh") { self.pressed.append("Start fresh") }.secondDialogAnswer()
                Button("Continue") { self.pressed.append("Continue") }
            })
        XCTAssertEqual(closed, 1)
        XCTAssertEqual(pressed, [])
    }

    private func press(_ key: String, in answers: some View) async throws {
        let window = NSWindow(
            contentRect: CGRect(x: 0, y: 0, width: 400, height: 300), styleMask: [.titled],
            backing: .buffered, defer: true)
        window.isReleasedWhenClosed = false
        window.contentView = NSHostingView(
            rootView: DialogSheet(
                dialog: EmpoDialog("Question" as String, emblem: "trash") { answers }
            ) { answer in
                self.closed += 1
                answer()
            })
        window.contentView?.layoutSubtreeIfNeeded()
        let event = try XCTUnwrap(
            NSEvent.keyEvent(
                with: .keyDown, location: .zero, modifierFlags: [], timestamp: 0,
                windowNumber: window.windowNumber, context: nil, characters: key,
                charactersIgnoringModifiers: key, isARepeat: false,
                keyCode: key == Self.escape ? 53 : 36))
        let before = closed
        try await waitUntil {
            self.closed > before || window.performKeyEquivalent(with: event)
        }
        try await waitUntil { self.closed > before }
    }
}
