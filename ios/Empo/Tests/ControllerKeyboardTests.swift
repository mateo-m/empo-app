// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Mateo M. Additional terms apply: see ADDITIONAL-TERMS.md.

import SwiftUI
import XCTest

@testable import Empo

final class ControllerKeyboardTextTests: XCTestCase {
    func testKeysTypeAndDeleteAtTheCaret() {
        var typed = ControllerKeyboardText("Lily", kind: .text)
        typed.perform(.caretLeft)
        typed.insert("l")
        XCTAssertEqual(typed.text, "Lilly")
        typed.perform(.delete)
        typed.perform(.delete)
        XCTAssertEqual(typed.text, "Liy")
        XCTAssertEqual(typed.caret, 2)
    }

    func testTheCaretStopsAtBothEnds() {
        var typed = ControllerKeyboardText("é👩‍👧", kind: .text)
        typed.perform(.caretRight)
        XCTAssertEqual(typed.caret, 2)
        for _ in 0..<3 { typed.perform(.caretLeft) }
        typed.perform(.delete)
        XCTAssertEqual(typed.caret, 0)
        XCTAssertEqual(typed.text, "é👩‍👧")
    }

    func testOneShiftLastsForOneLetterAndTwoStayUntilTheThird() {
        var typed = ControllerKeyboardText("", kind: .text)
        typed.perform(.shift)
        XCTAssertEqual(typed.rows[1].first, "Q")
        typed.insert("1")
        XCTAssertEqual(typed.shift, .once)
        typed.insert("Q")
        XCTAssertEqual(typed.shift, .off)
        typed.perform(.shift)
        typed.perform(.shift)
        typed.insert("Q")
        XCTAssertEqual(typed.shift, .locked)
        typed.perform(.shift)
        XCTAssertEqual(typed.rows[1].first, "q")
    }

    func testANewNameStartsWithACapitalLetterAndAnOldOneDoesNot() {
        XCTAssertEqual(ControllerKeyboardText("", kind: .name).shift, .once)
        XCTAssertEqual(ControllerKeyboardText("My layout", kind: .name).shift, .off)
        XCTAssertEqual(ControllerKeyboardText("", kind: .secret).shift, .off)
    }

    /// A password can have any of them.
    func testTheKeysTypeEveryPrintableASCIICharacter() {
        var typed = ControllerKeyboardText("", kind: .secret)
        var keys = Set(typed.rows.joined())
        typed.perform(.shift)
        keys.formUnion(typed.rows.joined())
        typed.perform(.symbols)
        keys.formUnion(typed.rows.joined())
        let printable = (0x21...0x7E).map { String(UnicodeScalar(UInt8($0))) }
        XCTAssertEqual(Set(printable).subtracting(keys), [])
    }
}

final class ControllerKeyboardTests: ControllerFocusTestCase {
    func testAOpensTheKeyboardAndItsButtonsEditTheField() async throws {
        let field = Typed()
        try await openKeyboard(on: field)
        focus.handle(.activate)
        focus.handle(.more)
        focus.handle(.type(.shift))
        try await Task.sleep(for: .milliseconds(50))
        focus.handle(.activate)
        XCTAssertEqual(field.text, "g G")
        focus.handle(.type(.delete))
        XCTAssertEqual(field.text, "g ")
        focus.handle(.type(.done))
        try await waitUntil { self.window.rootViewController?.presentedViewController == nil }
        XCTAssertEqual(field.text, "g ")
    }

    func testBClosesTheKeyboardAndKeepsTheText() async throws {
        let field = Typed()
        try await openKeyboard(on: field)
        focus.handle(.activate)
        focus.handle(.back)
        try await waitUntil { self.window.rootViewController?.presentedViewController == nil }
        XCTAssertEqual(field.text, "g")
        // Without the keyboard, its buttons do nothing.
        focus.handle(.type(.delete))
        XCTAssertEqual(field.text, "g")
    }

    func testAMovePastTheEndOfARowGoesToItsOtherEnd() async throws {
        let field = Typed()
        try await openKeyboard(on: field)
        for _ in 0..<5 { focus.handle(.move(.right)) }
        focus.handle(.activate)
        focus.handle(.move(.left))
        focus.handle(.activate)
        XCTAssertEqual(field.text, "al")
    }

    func testTheCaretStaysInViewWhenALongPasswordShows() async throws {
        let field = Typed()
        field.text = String(repeating: "W", count: 80)
        try await openKeyboard(on: field, kind: .secret)
        let sheet = try XCTUnwrap(window.rootViewController?.presentedViewController?.view)
        let line = try XCTUnwrap(scrollViews(in: sheet).first { $0.contentSize.width > $0.bounds.width })
        let hiddenWidth = line.contentSize.width
        func showsEnd() -> Bool {
            line.contentOffset.x + line.bounds.width > line.contentSize.width - 8
        }
        try await waitUntil(showsEnd)

        for _ in 0..<3 { focus.handle(.move(.up)) }
        focus.handle(.activate)

        try await waitUntil { line.contentSize.width > hiddenWidth * 1.2 }
        try await waitUntil(showsEnd)
    }

    private func scrollViews(in view: UIView) -> [UIScrollView] {
        view.subviews.flatMap { [$0 as? UIScrollView].compactMap { $0 } + scrollViews(in: $0) }
    }

    private func openKeyboard(on field: Typed, kind: ControllerKeyboardKind = .text) async throws {
        try await show(TypedField(field: field, kind: kind))
        focus.handle(.activate)
        let before = focus.focusedID
        try await waitUntil {
            self.focus.tick()
            return self.focus.hasScopeOverRoot && self.focus.focusedID != nil
                && self.focus.focusedID != before
                && self.window.rootViewController?.presentedViewController?.isBeingPresented == false
        }
    }
}

@MainActor
@Observable
private final class Typed {
    var text = ""
}

private struct TypedField: View {
    @Bindable var field: Typed
    let kind: ControllerKeyboardKind

    var body: some View {
        TextField("Name" as String, text: $field.text)
            .controllerKeyboard("Name", text: $field.text, kind: kind)
    }
}
