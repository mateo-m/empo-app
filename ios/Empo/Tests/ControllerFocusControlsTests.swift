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

    func testASliderReachesItsLowEndFromAValueSetByTouch() async throws {
        let model = Model()
        model.value = 0.21
        try await show(EmpoSlider(value: model.binding(\.value), in: 0.2...1))

        focus.handle(.move(.left))
        XCTAssertEqual(model.value, 0.2)
    }

    func testASliderEndsItsEditWhenItGoesAway() async throws {
        let model = Model()
        try await show(DisappearingSlider(model: model))

        focus.handle(.move(.right))
        XCTAssertEqual(model.edits, [true])

        model.option = "hidden"
        try await waitUntil { model.edits == [true, false] }
    }

    func testASegmentedPickerStopsAtItsEndsAndAGoesAround() async throws {
        let model = Model()
        try await show(SegmentedHost(model: model))

        for expected in ["b", "c", "c"] {
            focus.handle(.move(.right))
            XCTAssertEqual(model.option, expected)
        }
        focus.handle(.activate)
        XCTAssertEqual(model.option, "a")
    }

    func testAPickerWithNoOptionsIgnoresPresses() async throws {
        let model = Model()
        try await show(Text("None").controllerFocusAdjustable(model.binding(\.option), options: []))

        focus.handle(.move(.right))
        focus.handle(.move(.left))
        focus.handle(.activate)
        XCTAssertEqual(model.option, "a")
    }

    func testADisclosureTitleIsTranslatedOnlyWhenItIsWrittenInTheCode() {
        let tool = "RGSS"
        let written = EmpoDisclosureGroup("RGSS") { EmptyView() }
        let read = EmpoDisclosureGroup(tool) { EmptyView() }

        XCTAssertEqual(written.label {}.title, Text(LocalizedStringResource("RGSS")))
        XCTAssertEqual(read.label {}.title, Text(verbatim: "RGSS"))
        XCTAssertNotEqual(written.label {}.title, read.label {}.title)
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

    func testRightGoesThroughTheButtonOfARowBeforeWhatIsBesideTheRow() async throws {
        let model = Model()
        try await show(
            HStack {
                Color.clear
                    .frame(width: 200, height: 80)
                    .controllerFocusable { model.option = "row" }
                    .overlay(alignment: .trailing) { Button("Inside") { model.option = "inside" } }
                Button("Beside") { model.option = "beside" }
            })

        for (direction, expected) in [
            (ControllerFocusDirection.right, "inside"), (.right, "beside"), (.left, "inside"), (.left, "row"),
        ] {
            focus.handle(.move(direction))
            focus.handle(.activate)
            XCTAssertEqual(model.option, expected)
        }
    }

    func testAControlThatGoesAwayLetsGoOfItsAction() async throws {
        let model = Model()
        try await show(DisappearingButton(model: model))
        XCTAssertNotNil(model.action)

        model.option = "hidden"
        try await waitUntil { model.action == nil }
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
        // The controls learn that they have the focus in the next body pass.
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
    @ObservationIgnored weak var action: Action?

    func makeAction() -> Action {
        let action = Action()
        self.action = action
        return action
    }

    func binding<Value>(_ path: ReferenceWritableKeyPath<Model, Value>) -> Binding<Value> {
        Binding(get: { self[keyPath: path] }, set: { self[keyPath: path] = $0 })
    }
}

private struct DisappearingSlider: View {
    let model: Model

    var body: some View {
        if model.option != "hidden" {
            EmpoSlider(value: model.binding(\.value), in: 0...1) { model.edits.append($0) }
        }
    }
}

private final class Action {
    func run() {}
}

private struct DisappearingButton: View {
    let model: Model

    var body: some View {
        if model.option != "hidden" {
            let action = model.makeAction()
            Button("Press") { action.run() }
        }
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
