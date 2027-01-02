// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Mateo M. Additional terms apply: see ADDITIONAL-TERMS.md.

import AppKit
import SwiftUI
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

    /// SwiftUI has no promise about the views of a form, so a macOS that
    /// changes them fails here.
    func testARowOfAFormGetsTheCornersOfItsCard() throws {
        let places = (0..<3).map { _ in Place() }
        show(
            Form {
                ForEach(places.indices, id: \.self) { Text(verbatim: "Row").background(places[$0].anchor) }
            }
            .formStyle(.grouped))

        let anchors = try places.map { try XCTUnwrap($0.view) }
        let rows = try anchors.map { try XCTUnwrap(ControllerFocusPlatform.listRow(around: $0)) }

        XCTAssertGreaterThan(rows[0].radii.topLeading, 0)
        XCTAssertEqual(rows[0].radii.bottomLeading, 0)
        XCTAssertEqual(rows[1].radii, RectangleCornerRadii())
        XCTAssertEqual(rows[2].radii.topLeading, 0)
        XCTAssertEqual(rows[2].radii.bottomLeading, rows[0].radii.topLeading)
        for (anchor, row) in zip(anchors, rows) { XCTAssertTrue(row.frame.contains(anchor.bounds)) }
    }

    func testARowOfATableGetsTheShapeOfItsSelection() throws {
        struct Game: Identifiable { let id: Int }
        let place = Place()
        show(
            Table([Game(id: 0)]) {
                TableColumn("Title") { _ in Text(verbatim: "Row").background(place.anchor) }
                TableColumn("Added") { _ in Text(verbatim: "Today") }
            })

        let anchor = try XCTUnwrap(place.view)
        let row = try XCTUnwrap(ControllerFocusPlatform.listRow(around: anchor))

        XCTAssertGreaterThan(row.radii.topLeading, 0)
        XCTAssertEqual(row.frame.width, 380)
    }

    func testARowKeepsItsPlaceWhenRowsComeAboveIt() throws {
        struct Page: View {
            let place: Place
            @State private var rows = 1

            var body: some View {
                Form {
                    Section { Text(verbatim: "First") }
                    if rows > 1 { Section { ForEach(1..<rows, id: \.self) { Text(verbatim: "\($0)") } } }
                    Section { Button(String("Last")) {}.background(place.anchor) }
                }
                .formStyle(.grouped)
                .onAppear { rows = 3 }
            }
        }
        let place = Place()

        show(Page(place: place))

        XCTAssertNotNil(place.view?.window)
    }

    func testBClosesTheWindowThatPicksAFile() {
        window.orderFront(nil)
        defer { window.close() }
        window.isReleasedWhenClosed = false
        let panel = NSOpenPanel()
        var answer: NSApplication.ModalResponse?
        panel.beginSheetModal(for: window) { answer = $0 }
        RunLoop.main.run(until: Date(timeIntervalSinceNow: 1))
        XCTAssertIdentical(window.attachedSheet, panel)

        XCTAssertTrue(ControllerFocusPlatform.closeSystemScreen(in: panel))
        RunLoop.main.run(until: Date(timeIntervalSinceNow: 1))
        XCTAssertEqual(answer, .cancel)
        XCTAssertNil(window.attachedSheet)
    }

    private func show(_ content: some View) {
        let window = NSWindow(
            contentRect: CGRect(x: 0, y: 0, width: 400, height: 300), styleMask: [.titled],
            backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = NSHostingView(rootView: content.frame(width: 400, height: 300))
        window.contentView?.layoutSubtreeIfNeeded()
        addTeardownBlock { @MainActor in window.close() }
        RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.3))
    }
}

/// Holds the anchor view like a target does.
@MainActor
private final class Place {
    weak var view: NSView?
    var anchor: some View { ControllerFocusAnchor { self.view = $0 } }
}
