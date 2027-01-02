// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Mateo M. Additional terms apply: see ADDITIONAL-TERMS.md.

import SwiftUI
import XCTest

@testable import Empo

@MainActor
final class DialogTests: ControllerFocusTestCase {
    func testAStrayACancelsADestructiveDialog() async throws {
        let model = Model()
        try await open("Delete", model)

        focus.handle(.activate)
        try await waitUntil { model.item == nil }
        XCTAssertEqual(model.answers, [])
    }

    func testAAcceptsASafeDialogOnceTheDialogIsGone() async throws {
        let model = Model()
        try await open("Play", model)
        model.isClosedOnAnswer = { [window] in window?.rootViewController?.presentedViewController == nil }

        focus.handle(.activate)
        try await waitUntil { model.item == nil }
        XCTAssertEqual(model.answers, ["Play"])
        XCTAssertEqual(model.itemsOnAnswer, ["Play"])
        XCTAssertEqual(model.wasClosedOnAnswer, true)
    }

    func testBCancels() async throws {
        let model = Model()
        try await open("Play", model)

        focus.handle(.back)
        try await waitUntil { model.item == nil }
        XCTAssertEqual(model.answers, [])
    }

    func testStopImportDoesNotDeleteAGameWhoseImportEnded() async throws {
        let game = GameEntry(
            id: "game", container: nil, title: "Game", artworkPath: nil, status: .importing)
        let model = DeletionModel()
        try await show(DeletionHost(model: model))
        model.deletion = GameDeletion(game)
        try await waitUntil { isOpen }
        game.status = .ready
        window.layoutIfNeeded()

        focus.tick()
        focus.handle(.move(.right))
        focus.handle(.activate)
        try await waitUntil { model.deletion == nil }
        XCTAssertEqual(model.stopped, ["game"])
        XCTAssertEqual(model.deleted, [])
    }

    func testDeleteRemovesTheGame() async throws {
        let game = GameEntry(id: "game", container: nil, title: "Game", artworkPath: nil)
        let model = DeletionModel()
        try await show(DeletionHost(model: model))
        model.deletion = GameDeletion(game)
        try await waitUntil { isOpen }

        focus.tick()
        focus.handle(.move(.right))
        focus.handle(.activate)
        try await waitUntil { model.deletion == nil }
        XCTAssertEqual(model.deleted, ["game"])
    }

    func testTheNextQuestionComesAfterTheFirstOne() async throws {
        let model = Model()
        model.next = ["Play again"]
        try await open("Play", model)

        focus.handle(.activate)
        try await waitUntil { model.item?.id == "Play again" && isOpen }
        focus.tick()
        focus.handle(.activate)
        try await waitUntil { model.item == nil }
        XCTAssertEqual(model.answers, ["Play", "Play again"])
    }

    func testAnAnswerCanAskTheNextQuestion() async throws {
        let model = Model()
        model.nextOnAnswer = "Play again"
        try await open("Play", model)

        focus.handle(.activate)
        try await waitUntil { model.item?.id == "Play again" && isOpen }
    }

    func testADoublePressDoesNotAnswerTheDialogItOpens() async throws {
        let model = Model()
        try await show(DialogHost(model: model))
        try await duringTransition {
            model.item = Question(id: "Play")
        } until: {
            presented?.isBeingPresented == true
        }

        focus.handle(.activate)
        focus.handle(.activate)
        try await waitUntil { isOpen }
        XCTAssertEqual(model.item?.id, "Play")
    }

    /// A game that stops waits for the answer to its dialog.
    func testADialogTakesThePlaceOfAnOpenSheet() async throws {
        let model = Model()
        model.isSheetOpen = true
        try await show(DialogHost(model: model, replacesSheet: true))
        try await waitUntil { isOpen }

        model.item = Question(id: "Play")
        try await waitUntil { !model.isSheetOpen && isOpen }
        focus.tick()
        focus.handle(.activate)
        try await waitUntil { model.item == nil }
        XCTAssertEqual(model.answers, ["Play"])
    }

    func testADialogWaitsUntilTheOpenSheetCloses() async throws {
        let model = Model()
        model.isSheetOpen = true
        try await show(DialogHost(model: model))
        try await waitUntil { isOpen }

        model.item = Question(id: "Play")
        // Longer than a sheet takes to close.
        try await Task.sleep(for: .seconds(1))
        XCTAssertTrue(model.isSheetOpen && isOpen)
        XCTAssertEqual(model.item?.id, "Play")

        let sheet = presented
        model.isSheetOpen = false
        try await waitUntil { presented !== sheet && isOpen }
        focus.tick()
        focus.handle(.activate)
        try await waitUntil { model.item == nil }
        XCTAssertEqual(model.answers, ["Play"])
    }

    func testAMessageThatComesWhileADialogClosesShowsNext() async throws {
        let model = Model()
        try await open("Play", model)

        try await duringTransition {
            focus.handle(.back)
        } until: {
            presented?.isBeingDismissed == true
        }
        model.item = Question(id: "Play again")
        // A press between the two dialogs answers neither of them.
        try await press { model.item == nil }
        XCTAssertEqual(model.answers, ["Play again"])
    }

    func testAMessageThatComesWhileADialogIsOpenTakesItsPlace() async throws {
        let model = Model()
        try await show(DialogHost(model: model, replacesSheet: true))
        model.item = Question(id: "Play")
        try await waitUntil { isOpen }
        let first = presented

        model.item = Question(id: "Play again")
        try await waitUntil { presented !== first && isOpen }
        focus.tick()
        focus.handle(.activate)
        try await waitUntil { model.item == nil }
        XCTAssertEqual(model.answers, ["Play again"])
    }

    func testADialogInASheetKeepsTheSheet() async throws {
        let model = Model()
        try await openSteps(model)

        model.item = Question(id: "Play")
        try await waitUntil { presented?.presentedViewController?.isBeingPresented == false }
        focus.tick()
        focus.handle(.activate)
        try await waitUntil { model.item == nil }
        XCTAssertEqual(model.answers, ["Play"])
        XCTAssertTrue(model.isSheetOpen && isOpen)
    }

    func testAPercentSignInATitleStaysAsItIs() {
        let dialog = EmpoDialog("100% Orange %@" as String, emblem: "trash") {}
        XCTAssertEqual(String(localized: dialog.title), "100% Orange %@")
    }

    func testAGameNameInATitleIsNotTranslated() {
        let german = Locale(identifier: "de")
        XCTAssertEqual(String(localized: LocalizedStringResource("More", locale: german)), "Mehr")
        var title = EmpoDialog("More" as String, emblem: "trash") {}.title
        title.locale = german
        XCTAssertEqual(String(localized: title), "More")
    }

    func testBGoesBackOneStepAndThenClosesTheSheet() async throws {
        let model = Model()
        try await openSteps(model)
        focus.handle(.move(.down))

        // The second press comes before the new step is in place.
        focus.handle(.activate)
        focus.handle(.activate)
        try await waitUntil { model.isLaterStep }
        XCTAssertEqual(model.answers, [])

        // The first focus is on Back, so a stray A changes nothing.
        try await press { !model.isLaterStep }
        // The focus is back on the row that opened the step.
        try await press { model.isLaterStep }
        XCTAssertEqual(model.answers, [])
        try await Task.sleep(for: .milliseconds(50))

        focus.handle(.back)
        try await waitUntil { !model.isLaterStep }
        XCTAssertTrue(isOpen)
        // B does nothing until the first step is in place.
        try await waitUntil {
            focus.tick()
            return focus.focusedID != nil
        }
        focus.handle(.back)
        try await waitUntil { !model.isSheetOpen }
        XCTAssertEqual(model.answers, [])
    }

    // MARK: - Helpers

    private var presented: UIViewController? { window.rootViewController?.presentedViewController }

    private var isOpen: Bool {
        presented.map { !$0.isBeingPresented && !$0.isBeingDismissed } ?? false
    }

    /// Presses A until `isDone`, because a press does nothing while a step
    /// moves in.
    private func press(until isDone: () -> Bool) async throws {
        try await waitUntil {
            if !isDone() {
                focus.tick()
                focus.handle(.activate)
            }
            return isDone()
        }
    }

    /// A busy Mac can skip a whole transition between two looks at it, so it
    /// runs slowly until `isSeen`.
    private func duringTransition(_ start: () -> Void, until isSeen: () -> Bool) async throws {
        window.layer.speed = 0.1
        defer { window.layer.speed = 1 }
        start()
        try await waitUntil(isSeen)
    }

    private func open(_ id: String, _ model: Model) async throws {
        try await show(DialogHost(model: model))
        model.item = Question(id: id)
        try await waitUntil { isOpen }
        focus.tick()
        XCTAssertNotNil(focus.focusedID)
    }

    private func openSteps(_ model: Model) async throws {
        try await show(StepHost(model: model))
        model.isSheetOpen = true
        try await waitUntil { isOpen }
        focus.tick()
        XCTAssertNotNil(focus.focusedID)
    }
}

private struct Question: Identifiable, Equatable {
    let id: String
}

@MainActor
@Observable
private final class Model {
    var item: Question?
    var isSheetOpen = false
    var isLaterStep = false
    @ObservationIgnored var next: [String] = []
    @ObservationIgnored var nextOnAnswer: String?
    @ObservationIgnored var answers: [String] = []
    @ObservationIgnored var itemsOnAnswer: [String?] = []
    @ObservationIgnored var isClosedOnAnswer: () -> Bool = { false }
    @ObservationIgnored var wasClosedOnAnswer: Bool?

    func answer(_ id: String) {
        answers.append(id)
        itemsOnAnswer.append(item?.id)
        wasClosedOnAnswer = isClosedOnAnswer()
        if let nextOnAnswer {
            self.nextOnAnswer = nil
            item = Question(id: nextOnAnswer)
        }
    }
}

private struct DialogHost: View {
    @Bindable var model: Model
    var replacesSheet = false

    var body: some View {
        VStack {
            Button("Under the dialog") {}
                .empoSheet(isPresented: $model.isSheetOpen) {
                    StandardSheet(title: "Sheet" as String) { Button("In the sheet") {} }
                }
        }
        .questionDialog(model, replacesSheet: replacesSheet)
    }
}

extension View {
    fileprivate func questionDialog(_ model: Model, replacesSheet: Bool = false) -> some View {
        empoDialog(
            item: Binding(
                get: { model.item },
                set: { item in
                    model.item = item ?? (model.next.isEmpty ? nil : Question(id: model.next.removeFirst()))
                }),
            replacesSheet: replacesSheet
        ) { question in
            EmpoDialog("\(question.id)?" as String, emblem: "trash", message: Text(verbatim: "Why.")) {
                Button("Cancel", role: .cancel) {}
                Button(question.id, role: question.id == "Delete" ? .destructive : nil) {
                    model.answer(question.id)
                }
            }
        }
    }
}

@MainActor
@Observable
private final class DeletionModel {
    var deletion: GameDeletion?
    @ObservationIgnored var stopped: [String] = []
    @ObservationIgnored var deleted: [String] = []
}

private struct DeletionHost: View {
    @Bindable var model: DeletionModel

    var body: some View {
        Button("Under the dialog") {}
            .modifier(
                DeleteGameDialogs(
                    deletion: $model.deletion, saveRescueFailures: .constant([]),
                    onStopImport: { model.stopped.append($0.id) },
                    onDelete: { model.deleted.append($0.id) }, onDeleteDiscardingSaves: { _ in }))
    }
}

private struct StepHost: View {
    @Bindable var model: Model

    var body: some View {
        Button("Under the sheet") {}
            .empoSheet(isPresented: $model.isSheetOpen) {
                StandardSheet(
                    title: (model.isLaterStep ? "Quit?" : "More") as String,
                    barAction: model.isLaterStep
                        ? SheetBarAction("Back" as String, symbol: .back) { show(false) }
                        : SheetBarAction("Close" as String) { model.isSheetOpen = false }
                ) {
                    if model.isLaterStep {
                        Group {
                            SheetBodyText("Your progress will be lost." as String)
                            SheetDestructiveButton("Quit" as String) { model.answers.append("Quit") }
                        }
                        .transition(.sheetStep(.later))
                    } else {
                        VStack {
                            Button("Pause") { model.answers.append("Pause") }
                            Button("Quit") { show(true) }
                        }
                        .transition(.sheetStep(.first))
                    }
                }
                .questionDialog(model)
            }
    }

    private func show(_ isLater: Bool) {
        withAnimation(Motion.gentle) { model.isLaterStep = isLater }
    }
}
