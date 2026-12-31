// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Mateo M. Additional terms apply: see ADDITIONAL-TERMS.md.

import SwiftUI
import XCTest

@testable import Empo

/// Shows real controls on screen and sends them controller commands. The
/// views register with `ControllerFocus.shared`, so these tests use it.
@MainActor
final class ControllerFocusControlsTests: XCTestCase {
    private var focus: ControllerFocus { .shared }
    private var window: UIWindow!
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

    func testASliderStepsAndStopsAtItsEnds() async throws {
        let model = Model()
        try await show(
            EmpoSlider(value: model.binding(\.value), in: 0...1, step: 0.5) { model.edits.append($0) })

        focus.handle(.move(.right))
        XCTAssertEqual(model.value, 0.5)
        focus.handle(.move(.right))
        focus.handle(.move(.right))
        XCTAssertEqual(model.value, 1)
        focus.handle(.move(.left))
        focus.handle(.move(.left))
        focus.handle(.move(.left))
        XCTAssertEqual(model.value, 0)
    }

    func testASliderReportsOneEditFromItsFirstStepUntilTheFocusLeaves() async throws {
        let model = Model()
        try await show(
            VStack {
                EmpoSlider(value: model.binding(\.value), in: 0...1, step: 0.5) { model.edits.append($0) }
                Button("Below") {}
            })

        focus.handle(.move(.right))
        focus.handle(.move(.right))
        XCTAssertEqual(model.edits, [true])

        focus.handle(.move(.down))
        try await waitUntil { model.edits == [true, false] }
    }

    func testASegmentedPickerStopsAtItsEndsAndAGoesAround() async throws {
        let model = Model()
        try await show(SegmentedHost(model: model))

        for expected in ["b", "c", "c"] {
            focus.handle(.move(.right))
            XCTAssertEqual(model.option, expected)
            try await waitForUpdate()
        }
        focus.handle(.activate)
        XCTAssertEqual(model.option, "a")
    }

    func testAOpensThePageOfANavigationLinkInAList() async throws {
        let model = Model()
        try await show(
            NavigationStack {
                List {
                    EmpoNavigationLink("Open") {
                        Text("Page").onAppear { model.option = "opened" }
                    }
                }
            })

        focus.handle(.activate)
        try await waitUntil { model.option == "opened" }
    }

    // MARK: - Helpers

    /// Puts `content` on screen with its first control in focus.
    private func show(_ content: some View) async throws {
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
        try await waitForUpdate()
    }

    /// The controls read their new value in the next body pass.
    private func waitForUpdate() async throws {
        try await Task.sleep(for: .milliseconds(50))
    }

    private func waitUntil(
        file: StaticString = #filePath, line: UInt = #line, _ condition: () -> Bool
    ) async throws {
        for _ in 0..<100 where !condition() { try await Task.sleep(for: .milliseconds(50)) }
        XCTAssertTrue(condition(), file: file, line: line)
    }
}

@MainActor
@Observable
private final class Model {
    var value = 0.0
    var option = "a"
    @ObservationIgnored var edits: [Bool] = []

    func binding<Value>(_ path: ReferenceWritableKeyPath<Model, Value>) -> Binding<Value> {
        Binding(get: { self[keyPath: path] }, set: { self[keyPath: path] = $0 })
    }
}

private struct SegmentedHost: View {
    let model: Model

    var body: some View {
        EmpoSegmentedPicker(
            "Option", selection: model.binding(\.option), options: ["a", "b", "c"]
        ) { Text(verbatim: $0) }
    }
}
