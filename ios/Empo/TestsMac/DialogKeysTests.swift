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

    func testReturnDoesNotAnswerADestructiveQuestion() async throws {
        let answers = Group {
            Button("Cancel", role: .cancel) { self.pressed.append("Cancel") }
            Button("Delete", role: .destructive) { self.pressed.append("Delete") }
        }
        let window = open(answers)
        let returnPress = try event(Self.returnKey, in: window)
        for _ in 0..<5 {
            _ = window.performKeyEquivalent(with: returnPress)
            try await settle()
        }
        XCTAssertEqual(closed, 0)

        try await press(Self.escape, in: window)
        XCTAssertEqual(pressed, ["Cancel"])
    }

    private func press(_ key: String, in answers: some View) async throws {
        try await press(key, in: open(answers))
    }

    private func press(_ key: String, in window: NSWindow) async throws {
        let event = try event(key, in: window)
        let before = closed
        try await waitUntil {
            self.closed > before || window.performKeyEquivalent(with: event)
        }
        try await waitUntil { self.closed > before }
    }

    private func open(_ answers: some View) -> NSWindow {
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
        return window
    }

    private func event(_ key: String, in window: NSWindow) throws -> NSEvent {
        try XCTUnwrap(
            NSEvent.keyEvent(
                with: .keyDown, location: .zero, modifierFlags: [], timestamp: 0,
                windowNumber: window.windowNumber, context: nil, characters: key,
                charactersIgnoringModifiers: key, isARepeat: false,
                keyCode: key == Self.escape ? 53 : 36))
    }
}
