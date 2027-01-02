// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Mateo M. Additional terms apply: see ADDITIONAL-TERMS.md.

import GameProbe
import SwiftUI
import XCTest

@testable import Empo

@MainActor
final class ControllerFocusControlsTests: ControllerFocusTestCase {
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

    func testTheKeyListStartsAtTheKeyOfTheButton() async throws {
        for code in ["KeyZ", "Digit4", "Backspace"] {
            let scancode = try XCTUnwrap(KeyCodeTable.scancode(for: code))
            var picked: [Int32] = []
            try await show(KeyPickerList(scancode: scancode) { picked.append($0) })
            focus.handle(.activate)
            XCTAssertEqual(picked, [scancode], code)
        }
    }

    func testTheLayoutListStartsAtTheLayoutOfTheGame() async throws {
        let store = LayoutProfilesManager.store
        let tag = UUID().uuidString
        let names = (10..<50).map { "\(tag) \($0)" }
        let game = GameContainer(folderName: "layout-list-\(tag)")
        defer {
            for name in names { try? store.deleteProfile(name) }
            try? FileManager.default.removeItem(at: game.url)
        }
        try FileManager.default.createDirectory(at: game.gameURL, withIntermediateDirectories: true)
        for name in names {
            try LayoutProfilesManager.createProfileFromBuiltins(rawName: name, keys: GameKey.standard)
        }
        try store.writePin(.profile(names[30]), forGameFolder: game.url)

        try await show(LayoutProfilePickerSheet(container: game))
        focus.handle(.move(.down))
        focus.handle(.activate)
        XCTAssertEqual(store.loadPin(forGameFolder: game.url).pin, .profile(names[31]))
    }

    func testAMenuRunsTheChosenItemOnceItsSheetIsGoneAndBRunsNone() async throws {
        let model = Model()
        try await show(MenuHost(model: model))
        let control = focus.focusedID

        focus.handle(.activate)
        try await waitForMenu(over: control)
        focus.handle(.back)
        try await waitUntil { window.rootViewController?.presentedViewController == nil }
        focus.tick()
        XCTAssertEqual(focus.focusedID, control)
        XCTAssertEqual(model.edits, [])

        focus.handle(.activate)
        try await waitForMenu(over: control)
        focus.handle(.activate)
        try await waitUntil { model.option == "opened" }
        XCTAssertEqual(model.edits, [true])
    }

    private func waitForMenu(over control: ControllerFocusTargetID?) async throws {
        try await waitUntil {
            focus.tick()
            return focus.focusedID != nil && focus.focusedID != control
                && !ControllerFocusPlatform.isOpening(in: window)
        }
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

/// The selected item opens a sheet of its own.
private struct MenuHost: View {
    let model: Model
    @State private var showsPage = false

    var body: some View {
        Text("Menu")
            .controllerFocusMenu("Menu") {
                ControllerMenuOption(isSelected: false) {
                    model.edits.append(false)
                } label: {
                    Text("First")
                }
                ControllerMenuOption(isSelected: true) {
                    model.edits.append(true)
                    showsPage = true
                } label: {
                    Text("Selected")
                }
            }
            .empoSheet(isPresented: $showsPage) {
                Text("Page").onAppear { model.option = "opened" }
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
