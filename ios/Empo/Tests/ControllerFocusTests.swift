// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Mateo M. Additional terms apply: see ADDITIONAL-TERMS.md.

import GameController
import UIKit
import XCTest

@testable import Empo

/// Drives `ControllerFocus` the way the controller input does, with
/// targets whose anchors are views at known frames in a window.
@MainActor
final class ControllerFocusTests: XCTestCase {
    private var focus: ControllerFocus!
    private var window: UIWindow!
    /// Fills the window. A scope finds its text in its view.
    private var screen: UIViewController!
    private var content: UIView { screen.view }
    private var root: ControllerFocusScopeID!
    private var roots: [ControllerFocusScopeRoot] = []
    private var activated: [String] = []
    /// A bar button does not retain its target.
    private var barPresses: [BarPress] = []

    override func setUp() async throws {
        focus = ControllerFocus()
        window = UIWindow(frame: CGRect(x: 0, y: 0, width: 400, height: 800))
        screen = UIViewController()
        screen.view.frame = window.bounds
        window.addSubview(screen.view)
        root = ControllerFocusScopeID()
        roots = []
        activated = []
        barPresses = []
        open(root)
    }

    override func tearDown() async throws {
        focus = nil
        window = nil
        screen = nil
    }

    // MARK: - Moves

    func testDownGoesToTheCardBelowAndNotToTheOneBesideIt() {
        let grid = gridFrames(columns: 3, rows: 2)
        let candidates = grid.dropFirst().map { (id: ControllerFocusTargetID(), frame: $0) }
        let below = candidates[2]

        let next = ControllerFocus.nextTarget(from: grid[0], direction: .down, candidates: candidates)

        XCTAssertEqual(next, below.id)
    }

    func testRightFromTheLastColumnGoesNowhere() {
        let grid = gridFrames(columns: 3, rows: 2)
        let candidates = grid.enumerated().filter { $0.offset != 2 }.map {
            (id: ControllerFocusTargetID(), frame: $0.element)
        }

        XCTAssertNil(ControllerFocus.nextTarget(from: grid[2], direction: .right, candidates: candidates))
    }

    func testUpAndLeftMirrorDownAndRight() {
        let grid = gridFrames(columns: 3, rows: 2)
        let ids = grid.map { _ in ControllerFocusTargetID() }
        let candidates = Array(zip(ids, grid)).map { (id: $0.0, frame: $0.1) }

        XCTAssertEqual(
            ControllerFocus.nextTarget(from: grid[4], direction: .up, candidates: candidates), ids[1])
        XCTAssertEqual(
            ControllerFocus.nextTarget(from: grid[4], direction: .left, candidates: candidates), ids[3])
    }

    func testATargetInLineBeatsANearerOneOffToTheSide() {
        let button = CGRect(x: 10, y: 100, width: 40, height: 40)
        let row = (id: ControllerFocusTargetID(), frame: CGRect(x: 0, y: 400, width: 400, height: 50))
        let aside = (id: ControllerFocusTargetID(), frame: CGRect(x: 340, y: 150, width: 40, height: 40))

        let next = ControllerFocus.nextTarget(from: button, direction: .down, candidates: [aside, row])

        XCTAssertEqual(next, row.id)
    }

    func testRightStaysInTheRowWhileItHasATargetThere() {
        let button = CGRect(x: 0, y: 0, width: 40, height: 40)
        let farInRow = (id: ControllerFocusTargetID(), frame: CGRect(x: 300, y: 0, width: 40, height: 40))
        let nearBelow = (id: ControllerFocusTargetID(), frame: CGRect(x: 50, y: 50, width: 40, height: 40))
        let next = ControllerFocus.nextTarget(
            from: button, direction: .right, candidates: [nearBelow, farInRow])
        XCTAssertEqual(next, farInRow.id)
    }

    func testRightFromARowDoesNotGoToTheCloseButtonOverIt() {
        let close = addTarget("close", CGRect(x: 350, y: 0, width: 50, height: 50), in: root)
        close.assignedPriority = .last
        let row = addTarget("row", CGRect(x: 0, y: 100, width: 100, height: 50), in: root)
        focus.handle(.activate)
        focus.handle(.move(.right))
        XCTAssertEqual(focus.focusedID, row.id)
        focus.handle(.move(.up))
        XCTAssertEqual(focus.focusedID, close.id)
    }

    func testSidewaysFromAToolbarButtonDoesNotGoToTheRowsUnderIt() {
        let button = addTarget("button", CGRect(x: 200, y: 0, width: 50, height: 50), in: root)
        button.assignedPriority = .last
        addTarget("left", CGRect(x: 0, y: 100, width: 100, height: 50), in: root)
        addTarget("right", CGRect(x: 300, y: 100, width: 100, height: 50), in: root)
        focus.handle(.activate)
        focus.handle(.move(.up))
        XCTAssertEqual(focus.focusedID, button.id)
        focus.handle(.move(.left))
        XCTAssertEqual(focus.focusedID, button.id)
        focus.handle(.move(.right))
        XCTAssertEqual(focus.focusedID, button.id)
    }

    func testAMoveNeverLandsOnACardAroundTheOrigin() {
        let card = (id: ControllerFocusTargetID(), frame: CGRect(x: 0, y: 0, width: 200, height: 200))
        let stopButton = CGRect(x: 20, y: 20, width: 40, height: 40)

        XCTAssertNil(ControllerFocus.nextTarget(from: stopButton, direction: .down, candidates: [card]))
        XCTAssertNil(ControllerFocus.nextTarget(from: stopButton, direction: .right, candidates: [card]))
    }

    func testAMoveSkipsANeighborThatSitsALittleLowerInTheSameRow() {
        let gear = CGRect(x: 16, y: 60, width: 38, height: 38)
        let importButton = (
            id: ControllerFocusTargetID(), frame: CGRect(x: 300, y: 63, width: 80, height: 38)
        )

        XCTAssertNil(ControllerFocus.nextTarget(from: gear, direction: .down, candidates: [importButton]))
    }

    func testOfTwoSkippedControlsSideBySideTheOneInLineGetsTheFocus() {
        let origin = CGRect(x: 250, y: 0, width: 100, height: 40)
        let destination = CGRect(x: 250, y: 200, width: 100, height: 40)
        let left = (id: ControllerFocusTargetID(), frame: CGRect(x: 0, y: 100, width: 50, height: 40))
        let right = (id: ControllerFocusTargetID(), frame: CGRect(x: 400, y: 100, width: 50, height: 40))
        XCTAssertEqual(
            ControllerFocus.rowTarget(
                from: origin, to: destination, direction: .down, candidates: [left, right]), right.id)
    }

    func testDownFromAWideControlGoesToTheStartOfTheRowUnderIt() {
        _ = addTarget("wide", CGRect(x: 0, y: 0, width: 400, height: 50), in: root)
        let first = addTarget("first", CGRect(x: 0, y: 100, width: 120, height: 50), in: root)
        let middle = addTarget("middle", CGRect(x: 140, y: 100, width: 120, height: 50), in: root)
        _ = addTarget("last", CGRect(x: 280, y: 100, width: 120, height: 50), in: root)
        let under = addTarget("under", CGRect(x: 140, y: 200, width: 120, height: 50), in: root)
        focus.handle(.activate)
        focus.handle(.move(.down))
        XCTAssertEqual(focus.focusedID, first.id)
        focus.handle(.move(.right))
        focus.handle(.move(.down))
        XCTAssertEqual(focus.focusedID, under.id, "a control no wider than the row keeps its column")
        focus.handle(.move(.up))
        XCTAssertEqual(focus.focusedID, middle.id)
    }

    func testDownInsideACardGoesToItsNextControlAndNotToTheCard() {
        let card = (id: ControllerFocusTargetID(), frame: CGRect(x: 0, y: 0, width: 400, height: 300))
        let top = CGRect(x: 0, y: 0, width: 400, height: 50)
        let next = (id: ControllerFocusTargetID(), frame: CGRect(x: 0, y: 100, width: 400, height: 50))
        XCTAssertEqual(
            ControllerFocus.rowStart(from: top, to: next.frame, direction: .down, candidates: [card, next]),
            next.id)
    }

    func testRightEntersAButtonInsideARowAndLeftGoesBackToTheRow() {
        let row = (id: ControllerFocusTargetID(), frame: CGRect(x: 0, y: 0, width: 400, height: 60))
        let button = (id: ControllerFocusTargetID(), frame: CGRect(x: 340, y: 10, width: 40, height: 40))

        XCTAssertEqual(
            ControllerFocus.nestedTarget(from: row.frame, direction: .right, candidates: [button]), button.id)
        XCTAssertEqual(
            ControllerFocus.nestedTarget(from: button.frame, direction: .left, candidates: [row]), row.id)
        XCTAssertNil(ControllerFocus.nestedTarget(from: row.frame, direction: .left, candidates: [button]))
        XCTAssertNil(ControllerFocus.nestedTarget(from: row.frame, direction: .down, candidates: [button]))
    }

    func testLeftVisitsEachButtonInsideARowBeforeTheRow() {
        let row = (id: ControllerFocusTargetID(), frame: CGRect(x: 0, y: 0, width: 400, height: 60))
        let first = (id: ControllerFocusTargetID(), frame: CGRect(x: 280, y: 10, width: 40, height: 40))
        let last = (id: ControllerFocusTargetID(), frame: CGRect(x: 340, y: 10, width: 40, height: 40))

        XCTAssertEqual(
            ControllerFocus.nestedTarget(from: row.frame, direction: .right, candidates: [last, first]),
            first.id)
        XCTAssertEqual(
            ControllerFocus.nestedTarget(from: last.frame, direction: .left, candidates: [row, first]),
            first.id)
        XCTAssertEqual(
            ControllerFocus.nestedTarget(from: first.frame, direction: .left, candidates: [row, last]), row.id
        )
    }

    func testSidewaysGoesThroughARowWithAButtonAtEachEnd() {
        let row = (id: ControllerFocusTargetID(), frame: CGRect(x: 0, y: 0, width: 400, height: 60))
        let left = (id: ControllerFocusTargetID(), frame: CGRect(x: 20, y: 10, width: 40, height: 40))
        let right = (id: ControllerFocusTargetID(), frame: CGRect(x: 340, y: 10, width: 40, height: 40))

        XCTAssertEqual(
            ControllerFocus.nestedTarget(from: left.frame, direction: .right, candidates: [row, right]),
            row.id
        )
        XCTAssertEqual(
            ControllerFocus.nestedTarget(from: row.frame, direction: .right, candidates: [left, right]),
            right.id)
        XCTAssertEqual(
            ControllerFocus.nestedTarget(from: right.frame, direction: .left, candidates: [row, left]), row.id
        )
        XCTAssertEqual(
            ControllerFocus.nestedTarget(from: row.frame, direction: .left, candidates: [left, right]),
            left.id
        )
    }

    // MARK: - Focus and scopes

    func testTheFirstInputOnlyShowsTheFocus() {
        let first = addTarget("first", CGRect(x: 0, y: 0, width: 100, height: 50), in: root)
        addTarget("second", CGRect(x: 0, y: 100, width: 100, height: 50), in: root)

        focus.handle(.activate)
        XCTAssertTrue(focus.isActive)
        XCTAssertEqual(focus.focusedID, first.id)
        XCTAssertEqual(activated, [])

        focus.handle(.activate)
        XCTAssertEqual(activated, ["first"])
    }

    func testOnlyTheTopScopeIsReachable() {
        addTarget("root top", CGRect(x: 0, y: 0, width: 100, height: 50), in: root)
        addTarget("root bottom", CGRect(x: 0, y: 100, width: 100, height: 50), in: root)
        let sheet = ControllerFocusScopeID()
        open(sheet)
        let top = addTarget("sheet top", CGRect(x: 0, y: 400, width: 100, height: 50), in: sheet)
        let bottom = addTarget("sheet bottom", CGRect(x: 0, y: 500, width: 100, height: 50), in: sheet)

        focus.handle(.move(.down))
        XCTAssertEqual(focus.focusedID, top.id)
        focus.handle(.move(.down))
        XCTAssertEqual(focus.focusedID, bottom.id)
        focus.handle(.move(.up))
        focus.handle(.move(.up))
        XCTAssertEqual(focus.focusedID, top.id)
        XCTAssertTrue(focus.hasScopeOverRoot)
    }

    func testClosingASheetGivesTheFocusBackToTheTargetUnderIt() {
        addTarget("root top", CGRect(x: 0, y: 0, width: 100, height: 50), in: root)
        let opener = addTarget("opener", CGRect(x: 0, y: 100, width: 100, height: 50), in: root)
        focus.handle(.move(.down))
        focus.handle(.move(.down))
        XCTAssertEqual(focus.focusedID, opener.id)

        let sheet = ControllerFocusScopeID()
        open(sheet)
        let inSheet = addTarget("in sheet", CGRect(x: 0, y: 400, width: 100, height: 50), in: sheet)
        focus.tick()
        XCTAssertEqual(focus.focusedID, inSheet.id)

        focus.unregister(inSheet)
        focus.closeScope(sheet)
        XCTAssertEqual(focus.focusedID, opener.id)
        XCTAssertFalse(focus.hasScopeOverRoot)
    }

    func testBClosesTheTopScopeAndNothingUnderTheRoot() {
        addTarget("root", CGRect(x: 0, y: 0, width: 100, height: 50), in: root)
        focus.handle(.back)
        XCTAssertEqual(activated, [])

        var dismissals = 0
        let sheet = ControllerFocusScopeID()
        open(sheet) { dismissals += 1 }
        addTarget("in sheet", CGRect(x: 0, y: 400, width: 100, height: 50), in: sheet)

        focus.handle(.back)
        XCTAssertEqual(dismissals, 1)
    }

    func testATouchHidesTheFocusAndTheNextInputShowsItWhereItWas() {
        addTarget("top", CGRect(x: 0, y: 0, width: 100, height: 50), in: root)
        let bottom = addTarget("bottom", CGRect(x: 0, y: 100, width: 100, height: 50), in: root)
        focus.handle(.move(.down))
        focus.handle(.move(.down))

        focus.deactivate()
        XCTAssertFalse(focus.isActive)

        focus.handle(.move(.up))
        XCTAssertTrue(focus.isActive)
        XCTAssertEqual(focus.focusedID, bottom.id)
    }

    func testTheFocusShowsAgainAfterAGameUnlessATouchCameFirst() {
        addTarget("game", CGRect(x: 0, y: 0, width: 100, height: 50), in: root)
        focus.handle(.activate)

        focus.yieldToGame(afterPress: false)
        XCTAssertFalse(focus.isActive)
        // Each frame of the game yields again.
        focus.yieldToGame(afterPress: false)
        focus.tick()
        XCTAssertTrue(focus.isActive)

        focus.yieldToGame(afterPress: false)
        focus.deactivate()
        focus.tick()
        XCTAssertFalse(focus.isActive)
    }

    func testFocusGoesToTheNearestTargetWhenTheFocusedOneGoesAway() {
        let near = addTarget("near", CGRect(x: 0, y: 0, width: 100, height: 50), in: root)
        let gone = addTarget("gone", CGRect(x: 0, y: 100, width: 100, height: 50), in: root)
        addTarget("far", CGRect(x: 0, y: 600, width: 100, height: 50), in: root)
        focus.handle(.move(.down))
        focus.handle(.move(.down))
        XCTAssertEqual(focus.focusedID, gone.id)

        focus.unregister(gone)
        focus.tick()

        XCTAssertEqual(focus.focusedID, near.id)
    }

    func testFocusStaysInTheListWhenItsRowGoesAway() {
        let list = scrollView(height: 800, content: 800)
        let other = addTarget("other", CGRect(x: 0, y: 0, width: 300, height: 50), in: root, on: list)
        let gone = addTarget("gone", CGRect(x: 0, y: 300, width: 300, height: 50), in: root, on: list)
        addTarget("beside", CGRect(x: 340, y: 300, width: 40, height: 40), in: root)
        focus.handle(.move(.down))
        focus.handle(.move(.down))
        XCTAssertEqual(focus.focusedID, gone.id)

        focus.unregister(gone)
        focus.tick()

        XCTAssertEqual(focus.focusedID, other.id)
    }

    func testAButtonThatTurnsOffWhileItWorksKeepsTheFocus() {
        addTarget("import", CGRect(x: 0, y: 0, width: 400, height: 40), in: root)
        let sync = addTarget("sync", CGRect(x: 0, y: 100, width: 400, height: 40), in: root)
        addTarget("help", CGRect(x: 0, y: 200, width: 400, height: 40), in: root)
        for _ in 0..<2 { focus.handle(.move(.down)) }

        sync.isEnabled = false
        focus.tick()
        focus.handle(.activate)
        XCTAssertEqual(focus.focusedID, sync.id)
        XCTAssertEqual(activated, [])

        sync.isEnabled = true
        focus.handle(.activate)
        XCTAssertEqual(activated, ["sync"])
    }

    func testAMoveSkipsAButtonThatIsOff() {
        let top = addTarget("top", CGRect(x: 0, y: 0, width: 400, height: 40), in: root)
        addTarget("off", CGRect(x: 0, y: 100, width: 400, height: 40), in: root).isEnabled = false
        let bottom = addTarget("bottom", CGRect(x: 0, y: 200, width: 400, height: 40), in: root)
        focus.handle(.move(.down))
        XCTAssertEqual(focus.focusedID, top.id)

        focus.handle(.move(.down))
        XCTAssertEqual(focus.focusedID, bottom.id)
    }

    func testDownDoesNotSkipARowWhoseControlIsAtItsFarEnd() {
        let list = UIScrollView(frame: content.bounds)
        content.addSubview(list)
        addTarget("toggle", CGRect(x: 0, y: 0, width: 100, height: 40), in: root, on: list)
        let menu = addTarget("menu", CGRect(x: 250, y: 60, width: 50, height: 40), in: root, on: list)
        let button = addTarget("button", CGRect(x: 0, y: 180, width: 100, height: 40), in: root, on: list)
        focus.handle(.activate)

        focus.handle(.move(.down))
        XCTAssertEqual(focus.focusedID, menu.id)
        focus.handle(.move(.down))
        XCTAssertEqual(focus.focusedID, button.id)
        focus.handle(.move(.up))
        XCTAssertEqual(focus.focusedID, menu.id)
    }

    func testRightStaysInTheRowOfAList() {
        let list = UIScrollView(frame: content.bounds)
        content.addSubview(list)
        addTarget("menu", CGRect(x: 250, y: 0, width: 50, height: 40), in: root, on: list)
        let button = addTarget("button", CGRect(x: 0, y: 60, width: 100, height: 40), in: root, on: list)
        focus.handle(.activate)
        focus.handle(.move(.down))

        focus.handle(.move(.right))

        XCTAssertEqual(focus.focusedID, button.id)
    }

    func testSidewaysIntoAListGoesToItsSelectedOption() {
        let list = UIScrollView(frame: CGRect(x: 0, y: 0, width: 200, height: 400))
        content.addSubview(list)
        let selected = addTarget("selected", CGRect(x: 0, y: 0, width: 200, height: 50), in: root, on: list)
        selected.assignedPriority = .first
        let beside = addTarget("beside", CGRect(x: 0, y: 200, width: 200, height: 50), in: root, on: list)
        let detail = addTarget("detail", CGRect(x: 250, y: 200, width: 100, height: 50), in: root)
        focus.handle(.activate)
        focus.handle(.move(.right))
        XCTAssertEqual(focus.focusedID, detail.id)
        focus.handle(.move(.left))
        XCTAssertEqual(focus.focusedID, selected.id)

        selected.assignedPriority = .normal
        focus.handle(.move(.right))
        focus.handle(.move(.left))
        XCTAssertEqual(focus.focusedID, beside.id)
    }

    func testDownAtTheEndOfAListDoesNotGoToTheListBesideIt() {
        let list = UIScrollView(frame: CGRect(x: 0, y: 0, width: 200, height: 400))
        let details = UIScrollView(frame: CGRect(x: 200, y: 0, width: 200, height: 400))
        content.addSubview(list)
        content.addSubview(details)
        let row = addTarget("row", CGRect(x: 0, y: 0, width: 200, height: 50), in: root, on: list)
        addTarget("detail", CGRect(x: 0, y: 200, width: 200, height: 50), in: root, on: details)
        focus.handle(.activate)
        focus.handle(.move(.down))
        XCTAssertEqual(focus.focusedID, row.id)
    }

    func testYRunsTheMoreActionOfTheFocusedTarget() {
        let card = addTarget("card", CGRect(x: 0, y: 0, width: 100, height: 100), in: root)
        card.more = { [unowned self] in activated.append("card settings") }

        focus.handle(.more)
        focus.handle(.more)

        XCTAssertEqual(activated, ["card settings"])
    }

    func testLeftAndRightChangeAValueInPlaceOfMoving() {
        let slider = addTarget("slider", CGRect(x: 0, y: 0, width: 100, height: 50), in: root)
        slider.adjust = { [unowned self] in activated.append("\($0)") }
        addTarget("beside", CGRect(x: 200, y: 0, width: 100, height: 50), in: root)
        focus.handle(.activate)

        focus.handle(.move(.right))
        focus.handle(.move(.left))

        XCTAssertEqual(activated, ["1", "-1"])
        XCTAssertEqual(focus.focusedID, slider.id)
    }

    func testAPageStartsOnItsSelectedOption() {
        addTarget("close", CGRect(x: 0, y: 0, width: 50, height: 50), in: root).assignedPriority = .last
        addTarget("option", CGRect(x: 0, y: 100, width: 100, height: 50), in: root)
        let selected = addTarget("selected", CGRect(x: 0, y: 200, width: 100, height: 50), in: root)
        selected.assignedPriority = .first

        focus.handle(.move(.down))

        XCTAssertEqual(focus.focusedID, selected.id)
    }

    func testAPageStartsOnItsMainContentInViewBeforeTheOneScrolledAway() {
        let list = scrollView(height: 800, content: 2000)
        list.contentOffset.y = 400
        addTarget("away", CGRect(x: 0, y: 0, width: 300, height: 50), in: root, on: list)
            .assignedPriority = .first
        let inView = addTarget("in view", CGRect(x: 0, y: 600, width: 300, height: 50), in: root, on: list)
        inView.assignedPriority = .first

        focus.handle(.move(.down))

        XCTAssertEqual(focus.focusedID, inView.id)
    }

    func testTheFirstPressAfterTouchTypingFocusesTheEditedField() {
        addTarget("first", CGRect(x: 0, y: 0, width: 400, height: 40), in: root)
        let edited = addTarget("edited", CGRect(x: 0, y: 100, width: 400, height: 40), in: root)
        let field = UITextField(frame: CGRect(x: 10, y: 105, width: 380, height: 30))
        content.addSubview(field)
        window.rootViewController = screen
        window.makeKeyAndVisible()
        focus.window = window
        XCTAssertTrue(field.becomeFirstResponder())

        focus.handle(.move(.down))

        XCTAssertEqual(focus.focusedID, edited.id)
    }

    func testACloseButtonGivesTheFocusToContentThatComesLater() {
        let close = addTarget("close", CGRect(x: 0, y: 0, width: 50, height: 50), in: root)
        close.assignedPriority = .last
        focus.handle(.move(.down))
        XCTAssertEqual(focus.focusedID, close.id)

        let row = addTarget("row", CGRect(x: 0, y: 100, width: 100, height: 50), in: root)
        focus.tick()

        XCTAssertEqual(focus.focusedID, row.id)
    }

    func testADestructiveAnswerLeavesTheFirstFocusToACancelOutOfView() {
        let scroll = scrollView(height: 100, content: 400)
        let delete = addTarget("delete", CGRect(x: 0, y: 0, width: 200, height: 50), in: root, on: scroll)
        delete.assignedPriority = .destructive
        let cancel = addTarget("cancel", CGRect(x: 0, y: 200, width: 200, height: 50), in: root, on: scroll)

        focus.handle(.activate)
        XCTAssertEqual(focus.focusedID, cancel.id)
    }

    // MARK: - Pages

    func testGoingBackFindsTheRowThatOpenedThePage() {
        let first = page()
        let navigation = UINavigationController(rootViewController: first)
        window.rootViewController = navigation
        window.isHidden = false
        window.layoutIfNeeded()
        addTarget("top row", CGRect(x: 0, y: 200, width: 100, height: 50), in: root, on: first.view)
        let opener = addTarget(
            "opener", CGRect(x: 0, y: 500, width: 100, height: 50), in: root, on: first.view)
        focus.handle(.move(.down))
        focus.handle(.move(.down))
        XCTAssertEqual(focus.focusedID, opener.id)

        let second = page()
        navigation.pushViewController(second, animated: false)
        window.layoutIfNeeded()
        let top = addTarget(
            "pushed top", CGRect(x: 0, y: 200, width: 100, height: 50), in: root, on: second.view)
        addTarget("pushed row", CGRect(x: 0, y: 500, width: 100, height: 50), in: root, on: second.view)
        focus.tick()
        XCTAssertEqual(focus.focusedID, top.id)

        navigation.popViewController(animated: false)
        window.layoutIfNeeded()
        focus.tick()
        XCTAssertEqual(focus.focusedID, opener.id)
    }

    func testAPageOnItsWayOutHasNoReachableTargets() {
        let first = page()
        let navigation = UINavigationController(rootViewController: first)
        window.rootViewController = navigation
        window.isHidden = false
        let second = page()
        navigation.pushViewController(second, animated: false)
        window.layoutIfNeeded()
        XCTAssertIdentical(ControllerFocusPlatform.frontPage(of: second.view), second)

        navigation.popViewController(animated: true)

        XCTAssertNil(ControllerFocusPlatform.frontPage(of: second.view))
    }

    func testMovesReachABarButtonAndAPressesIt() {
        let first = page()
        first.navigationItem.trailingItemGroups = [barButton("done").creatingFixedGroup()]
        let scope = openNavigation(first)
        let row = addTarget(
            "row", CGRect(x: 0, y: 300, width: 400, height: 50), in: scope, on: first.view)
        focus.handle(.move(.up))
        XCTAssertEqual(focus.focusedID, row.id)

        focus.handle(.move(.up))
        focus.handle(.activate)

        XCTAssertEqual(activated, ["done"])
    }

    func testASecondBDuringAStepBackDoesNotCloseTheSheet() {
        let sheet = ControllerFocusScopeID()
        var isClosed = false
        open(sheet) { isClosed = true }
        let icon = addTarget("icon", CGRect(x: 0, y: 0, width: 44, height: 44), in: sheet)
        icon.isBack = true
        let old = addTarget("old", CGRect(x: 0, y: 60, width: 100, height: 50), in: sheet)
        focus.handle(.activate)

        focus.handle(.back)
        icon.isBack = false
        focus.handle(.back)
        XCTAssertEqual(activated, ["icon"])
        XCTAssertFalse(isClosed)

        focus.unregister(old)
        addTarget("new", CGRect(x: 0, y: 60, width: 100, height: 50), in: sheet)
        focus.tick()
        focus.handle(.back)
        XCTAssertTrue(isClosed)
    }

    func testBEndsAModeOfAScreenThatNothingCloses() {
        addTarget("game", CGRect(x: 0, y: 0, width: 100, height: 50), in: root)
        var ended = 0
        focus.setShortcuts(ControllerFocusShortcuts(back: { ended += 1 }), in: root)
        let sheet = ControllerFocusScopeID()
        open(sheet) {}
        addTarget("in sheet", CGRect(x: 0, y: 400, width: 100, height: 50), in: sheet)

        focus.handle(.back)
        XCTAssertEqual(ended, 0)

        focus.closeScope(sheet)
        focus.handle(.back)
        XCTAssertEqual(ended, 1)
    }

    func testBPressesThePagesOwnBackButton() {
        var dismissals = 0
        let first = page()
        first.navigationItem.leftBarButtonItem = barButton("save and leave")
        openNavigation(first) { dismissals += 1 }

        focus.handle(.back)

        XCTAssertEqual(activated, ["save and leave"])
        XCTAssertEqual(dismissals, 0)
    }

    func testAPressOnAListRowSelectsIt() throws {
        let list = RowList(frame: window.bounds)
        window.isHidden = false
        content.addSubview(list)
        list.layoutIfNeeded()
        let cell = try XCTUnwrap(list.cellForItem(at: IndexPath(item: 1, section: 0)))
        let label = UIView()
        cell.contentView.addSubview(label)

        ControllerFocusPlatform.selectRow(around: label)

        XCTAssertEqual(list.selected, [1])
    }

    func testAScreenOverTheTopScopeKeepsPressesFromIt() {
        let controller = page()
        window.rootViewController = controller
        window.isHidden = false
        let scope = ControllerFocusScopeID()
        open(scope, view: controller.view)
        addTarget("row", CGRect(x: 0, y: 200, width: 100, height: 50), in: scope, on: controller.view)
        focus.window = window
        focus.handle(.activate)
        focus.handle(.activate)
        XCTAssertEqual(activated, ["row"])

        controller.present(
            UIAlertController(title: "", message: nil, preferredStyle: .alert), animated: false)
        focus.handle(.activate)
        XCTAssertEqual(activated, ["row"])
    }

    func testBClosesAShareSheetAndNotTheScreenUnderIt() async {
        let controller = page()
        window.rootViewController = controller
        window.isHidden = false
        let scope = ControllerFocusScopeID()
        var isClosed = false
        open(scope, view: controller.view) { isClosed = true }
        focus.window = window
        let share = UIActivityViewController(activityItems: ["report"], applicationActivities: nil)
        share.popoverPresentationController?.sourceView = controller.view
        await withCheckedContinuation { shown in
            controller.present(share, animated: false) { shown.resume() }
        }
        XCTAssertIdentical(controller.presentedViewController, share)

        focus.handle(.back)

        XCTAssertTrue(share.isBeingDismissed || controller.presentedViewController == nil)
        XCTAssertFalse(isClosed)
    }

    // MARK: - Scrolling

    func testAMoveScrollsTheListToItsEndBeforeItLeavesForAPinnedButton() {
        let scrollView = scrollView(height: 600, content: 700)
        addTarget("row", CGRect(x: 0, y: 500, width: 100, height: 50), in: root, on: scrollView)
        let pinned = addTarget("pinned", CGRect(x: 0, y: 650, width: 100, height: 50), in: root)
        focus.handle(.move(.up))
        focus.handle(.move(.down))
        XCTAssertNotEqual(focus.focusedID, pinned.id)

        scrollView.setContentOffset(CGPoint(x: 0, y: 100), animated: false)
        focus.tick()
        XCTAssertEqual(focus.focusedID, pinned.id)
    }

    func testAMoveDownLeavesAListThatRestsPastItsEnd() {
        let scrollView = scrollView(height: 600, content: 700)
        addTarget("row", CGRect(x: 0, y: 500, width: 100, height: 50), in: root, on: scrollView)
        let pinned = addTarget("pinned", CGRect(x: 0, y: 650, width: 100, height: 50), in: root)
        focus.handle(.move(.up))
        scrollView.setContentOffset(CGPoint(x: 0, y: 200), animated: false)

        focus.handle(.move(.down))

        XCTAssertEqual(focus.focusedID, pinned.id)
        XCTAssertEqual(scrollView.contentOffset.y, 200)
    }

    func testAButtonThatOnlyTypesDoesNotStopAMoveThatWaitsForAScroll() {
        let scrollView = scrollView(height: 600, content: 700)
        addTarget("row", CGRect(x: 0, y: 500, width: 100, height: 50), in: root, on: scrollView)
        let pinned = addTarget("pinned", CGRect(x: 0, y: 650, width: 100, height: 50), in: root)
        focus.handle(.move(.up))
        focus.handle(.move(.down))
        focus.handle(.type(.delete))

        scrollView.setContentOffset(CGPoint(x: 0, y: 100), animated: false)
        focus.tick()
        XCTAssertEqual(focus.focusedID, pinned.id)
    }

    func testAMoveWithNowhereToGoScrollsTheTextOverPinnedButtons() {
        let scrollView = scrollView(height: 600, content: 2000)
        addTarget("pinned", CGRect(x: 0, y: 650, width: 100, height: 50), in: root)
        focus.handle(.move(.down))
        XCTAssertEqual(scrollView.contentOffset.y, 0)

        focus.handle(.move(.down))
        let scrolled = expectation(
            for: NSPredicate { _, _ in scrollView.contentOffset.y > 300 }, evaluatedWith: nil)
        wait(for: [scrolled], timeout: 5)
    }

    func testAMoveThatWaitsForAScrollDoesNotCarryOverIntoASheet() {
        let scrollView = scrollView(height: 600, content: 2000)
        addTarget("row", CGRect(x: 0, y: 100, width: 100, height: 50), in: root, on: scrollView)
        focus.handle(.move(.down))
        focus.handle(.move(.down))

        let sheet = ControllerFocusScopeID()
        open(sheet)
        let top = addTarget("sheet top", CGRect(x: 0, y: 400, width: 100, height: 50), in: sheet)
        addTarget("sheet bottom", CGRect(x: 0, y: 500, width: 100, height: 50), in: sheet)
        focus.tick()
        focus.tick()

        XCTAssertEqual(focus.focusedID, top.id)
    }

    func testAPageThatGrowsWhileItScrollsStillShowsTheWholeTarget() {
        let scrollView = scrollView(height: 600, content: 650)
        addTarget("last row", CGRect(x: 0, y: 640, width: 100, height: 50), in: root, on: scrollView)
        focus.handle(.move(.down))
        scrollView.contentSize.height = 760

        let revealed = expectation(
            for: NSPredicate { [unowned self] _, _ in
                focus.tick()
                return scrollView.contentOffset.y >= 90
            }, evaluatedWith: nil)
        wait(for: [revealed], timeout: 5)
    }

    func testAPressDoesNothingUnderAWebSignIn() {
        addTarget("first", CGRect(x: 0, y: 0, width: 100, height: 50), in: root)
        focus.handle(.activate)
        focus.pauses += 1
        focus.handle(.activate)
        XCTAssertEqual(activated, [])
        focus.pauses -= 1
        focus.handle(.activate)
        XCTAssertEqual(activated, ["first"])
    }

    // MARK: - Input

    func testAHeldDirectionTakesOverWhenTheOtherArmOfADiagonalLetsGo() throws {
        let slider = addTarget("slider", CGRect(x: 0, y: 0, width: 100, height: 50), in: root)
        let beside = addTarget("beside", CGRect(x: 200, y: 0, width: 100, height: 50), in: root)
        let pad = makePad()
        let dpad = try XCTUnwrap(pad.extendedGamepad?.dpad)
        let input = ControllerFocusInput(focus: focus) { true }
        input.start()
        defer { input.stop() }
        NotificationCenter.default.post(name: .GCControllerDidConnect, object: pad)
        focus.handle(.activate)
        XCTAssertEqual(focus.focusedID, slider.id)

        dpad.setValueForXAxis(1, yAxis: 1)
        RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.1))
        XCTAssertEqual(focus.focusedID, slider.id, "up is first, and nothing is above")
        dpad.setValueForXAxis(1, yAxis: 0)

        let moved = expectation(
            for: NSPredicate { [unowned self] _, _ in focus.focusedID == beside.id }, evaluatedWith: nil)
        wait(for: [moved], timeout: 5)
    }

    func testAStickThatRestsOffCenterDoesNotKeepADPadMoveGoing() throws {
        addTarget("first", CGRect(x: 0, y: 0, width: 100, height: 50), in: root)
        let second = addTarget("second", CGRect(x: 120, y: 0, width: 100, height: 50), in: root)
        addTarget("third", CGRect(x: 240, y: 0, width: 100, height: 50), in: root)
        let pad = makePad()
        let gamepad = try XCTUnwrap(pad.extendedGamepad)
        let input = ControllerFocusInput(focus: focus) { true }
        input.start()
        defer { input.stop() }
        NotificationCenter.default.post(name: .GCControllerDidConnect, object: pad)
        focus.handle(.activate)
        gamepad.leftThumbstick.setValueForXAxis(0.4, yAxis: 0)

        gamepad.dpad.setValueForXAxis(1, yAxis: 0)
        runUntil { focus.focusedID == second.id }
        gamepad.dpad.setValueForXAxis(0, yAxis: 0)

        // Longer than a held direction takes to move again.
        RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.8))
        XCTAssertEqual(focus.focusedID, second.id)
    }

    func testAHeldShoulderButtonMovesTheCaretOnAfterAShortDelete() throws {
        addTarget("key", CGRect(x: 0, y: 0, width: 100, height: 50), in: root)
        var typed: [ControllerKeyboardShortcut] = []
        focus.setKeyboard({ typed.append($0) }, in: root)
        let pad = makePad()
        let gamepad = try XCTUnwrap(pad.extendedGamepad)
        let input = ControllerFocusInput(focus: focus) { true }
        input.start()
        defer { input.stop() }
        NotificationCenter.default.post(name: .GCControllerDidConnect, object: pad)
        focus.handle(.activate)

        gamepad.leftShoulder.setValue(1)
        runUntil { typed == [.caretLeft] }
        gamepad.buttonX.setValue(1)
        runUntil { typed == [.caretLeft, .delete] }
        gamepad.buttonX.setValue(0)
        runUntil { typed.count >= 4 }
        XCTAssertEqual(Array(typed.prefix(4)), [.caretLeft, .delete, .caretLeft, .caretLeft])
    }

    func testAKeyboardButtonDoesNotStopAHeldDirectionOutsideTheKeyboard() throws {
        addTarget("first", CGRect(x: 0, y: 0, width: 100, height: 50), in: root)
        let second = addTarget("second", CGRect(x: 120, y: 0, width: 100, height: 50), in: root)
        let third = addTarget("third", CGRect(x: 240, y: 0, width: 100, height: 50), in: root)
        let pad = makePad()
        let gamepad = try XCTUnwrap(pad.extendedGamepad)
        let input = ControllerFocusInput(focus: focus) { true }
        input.start()
        defer { input.stop() }
        NotificationCenter.default.post(name: .GCControllerDidConnect, object: pad)
        focus.handle(.activate)

        gamepad.dpad.setValueForXAxis(1, yAxis: 0)
        runUntil { focus.focusedID == second.id }
        gamepad.buttonX.setValue(1)
        runUntil { focus.focusedID == third.id }
        XCTAssertEqual(focus.focusedID, third.id)
    }

    // MARK: - Helpers

    /// A pad stays in `GCController.controllers()` after its test, so it
    /// must not hold a button then.
    private func makePad() -> GCController {
        let pad = GCController.withExtendedGamepad()
        addTeardownBlock { @MainActor in
            guard let gamepad = pad.extendedGamepad else { return }
            gamepad.dpad.setValueForXAxis(0, yAxis: 0)
            gamepad.leftThumbstick.setValueForXAxis(0, yAxis: 0)
            for button in [gamepad.leftShoulder, gamepad.buttonX] { button.setValue(0) }
        }
        return pad
    }

    /// A predicate expectation looks once a second, and by then a held
    /// button has repeated.
    private func runUntil(_ condition: () -> Bool) {
        let deadline = Date(timeIntervalSinceNow: 5)
        while !condition(), deadline.timeIntervalSinceNow > 0 {
            RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.01))
        }
    }

    private func open(
        _ scope: ControllerFocusScopeID, view: UIView? = nil, dismiss: (() -> Void)? = nil
    ) {
        let root = ControllerFocusScopeRoot()
        root.view = view ?? scopeMarker()
        roots.append(root)
        focus.openScope(scope, root: root, dismiss: dismiss)
    }

    /// SwiftUI puts the view that marks a scope in a container of its own,
    /// beside the content and not around it.
    private func scopeMarker() -> UIView {
        let container = UIView(frame: content.bounds)
        let marker = UIView(frame: container.bounds)
        container.addSubview(marker)
        content.addSubview(container)
        return marker
    }

    /// Puts a navigation stack in the window, in a scope of its own.
    @discardableResult
    private func openNavigation(
        _ first: UIViewController, dismiss: (() -> Void)? = nil
    ) -> ControllerFocusScopeID {
        let navigation = UINavigationController(rootViewController: first)
        window.rootViewController = navigation
        window.isHidden = false
        window.layoutIfNeeded()
        focus.window = window
        let scope = ControllerFocusScopeID()
        open(scope, view: first.view, dismiss: dismiss)
        return scope
    }

    /// An item with a target and an action, the kind SwiftUI makes.
    private func barButton(_ name: String) -> UIBarButtonItem {
        let press = BarPress { [unowned self] in activated.append(name) }
        barPresses.append(press)
        return UIBarButtonItem(title: name, style: .plain, target: press, action: #selector(BarPress.run))
    }

    private func page() -> UIViewController {
        let controller = UIViewController()
        controller.view.frame = window.bounds
        return controller
    }

    private func scrollView(height: CGFloat, content contentHeight: CGFloat) -> UIScrollView {
        let scrollView = UIScrollView(frame: CGRect(x: 0, y: 0, width: 400, height: height))
        scrollView.contentInsetAdjustmentBehavior = .never
        scrollView.contentSize = CGSize(width: 400, height: contentHeight)
        window.isHidden = false
        content.addSubview(scrollView)
        return scrollView
    }

    @discardableResult
    private func addTarget(
        _ name: String, _ frame: CGRect, in scope: ControllerFocusScopeID, on view: UIView? = nil
    ) -> ControllerFocusTarget {
        let anchor = UIView(frame: frame)
        (view ?? content).addSubview(anchor)
        let target = ControllerFocusTarget()
        target.anchor = anchor
        target.activate = { [unowned self] in activated.append(name) }
        focus.register(target, in: scope)
        return target
    }

    /// 100 pt cards with 12 pt gaps, row by row.
    private func gridFrames(columns: Int, rows: Int) -> [CGRect] {
        (0..<rows).flatMap { row in
            (0..<columns).map { column in
                CGRect(x: CGFloat(column) * 112, y: CGFloat(row) * 112, width: 100, height: 100)
            }
        }
    }
}

private final class BarPress: NSObject {
    private let action: () -> Void

    init(action: @escaping () -> Void) {
        self.action = action
    }

    @objc func run() {
        action()
    }
}

/// Three rows that record which one was selected.
private final class RowList: UICollectionView, UICollectionViewDataSource, UICollectionViewDelegate {
    private(set) var selected: [Int] = []

    init(frame: CGRect) {
        super.init(
            frame: frame,
            collectionViewLayout: UICollectionViewCompositionalLayout.list(using: .init(appearance: .plain)))
        register(UICollectionViewCell.self, forCellWithReuseIdentifier: "row")
        dataSource = self
        delegate = self
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("not in a storyboard")
    }

    func collectionView(_ collectionView: UICollectionView, numberOfItemsInSection section: Int) -> Int {
        3
    }

    func collectionView(
        _ collectionView: UICollectionView, cellForItemAt indexPath: IndexPath
    ) -> UICollectionViewCell {
        collectionView.dequeueReusableCell(withReuseIdentifier: "row", for: indexPath)
    }

    func collectionView(_ collectionView: UICollectionView, didSelectItemAt indexPath: IndexPath) {
        selected.append(indexPath.item)
    }
}
