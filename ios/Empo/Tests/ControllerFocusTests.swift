// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Mateo M. Additional terms apply: see ADDITIONAL-TERMS.md.

import UIKit
import XCTest

@testable import Empo

/// Drives `ControllerFocus` the way the controller input does, with
/// targets whose anchors are views at known frames in a window.
@MainActor
final class ControllerFocusTests: XCTestCase {
    private var focus: ControllerFocus!
    private var window: UIWindow!
    private var root: ControllerFocusScopeID!
    private var activated: [String] = []

    override func setUp() async throws {
        focus = ControllerFocus()
        window = UIWindow(frame: CGRect(x: 0, y: 0, width: 400, height: 800))
        root = ControllerFocusScopeID()
        activated = []
        focus.openScope(root, dismiss: nil)
    }

    override func tearDown() async throws {
        focus = nil
        window = nil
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
        focus.openScope(sheet, dismiss: nil)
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
        focus.openScope(sheet, dismiss: nil)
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
        focus.openScope(sheet) { dismissals += 1 }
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

    func testTheDefaultTargetTakesTheFirstFocus() {
        addTarget("top", CGRect(x: 0, y: 0, width: 100, height: 50), in: root)
        let preferred = addTarget("preferred", CGRect(x: 0, y: 300, width: 100, height: 50), in: root)
        preferred.isDefault = true

        focus.handle(.activate)

        XCTAssertEqual(focus.focusedID, preferred.id)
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

    func testYRunsTheMoreActionOfTheFocusedTarget() {
        let card = addTarget("card", CGRect(x: 0, y: 0, width: 100, height: 100), in: root)
        card.more = { [unowned self] in activated.append("card settings") }

        focus.handle(.more)
        focus.handle(.more)

        XCTAssertEqual(activated, ["card settings"])
    }

    // MARK: - Helpers

    @discardableResult
    private func addTarget(
        _ name: String, _ frame: CGRect, in scope: ControllerFocusScopeID
    ) -> ControllerFocusTarget {
        let anchor = UIView(frame: frame)
        window.addSubview(anchor)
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
