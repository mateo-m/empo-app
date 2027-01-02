// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Mateo M. Additional terms apply: see ADDITIONAL-TERMS.md.

import SwiftUI
import XCTest

@testable import Empo

final class ControllerFocusRingTests: XCTestCase {
    private let card = CGRect(x: 20, y: 100, width: 300, height: 150)
    private let scope = ControllerFocusScopeID()

    // MARK: - Shape

    func testARowTakesOnlyTheCornersItSharesWithItsCard() {
        XCTAssertEqual(row(0)?.radii, radii(top: 12, bottom: 0))
        XCTAssertEqual(row(1)?.radii, radii(top: 0, bottom: 0))
        XCTAssertEqual(row(2)?.radii, radii(top: 0, bottom: 12))
        XCTAssertEqual(
            ControllerFocusOutline(row: card, in: card, radius: 12)?.radii, radii(top: 12, bottom: 12))
    }

    func testAButtonInsideARowKeepsItsOwnShape() {
        let button = CGRect(x: 250, y: 105, width: 60, height: 40)

        XCTAssertNil(ControllerFocusOutline(row: button, in: card, radius: 12))
    }

    func testTheCornersGoAroundTheSameCenterAsTheCornersOfTheControl() {
        let outline = ControllerFocusOutline(
            around: card, ring: .rounded(12), outset: CGSize(around: 6))

        XCTAssertEqual(outline.frame, CGRect(x: 14, y: 94, width: 312, height: 162))
        XCTAssertEqual(outline.radii, radii(top: 18, bottom: 18))
    }

    func testACornerIsNeverLargerThanHalfTheRing() {
        let outline = ControllerFocusOutline(
            around: CGRect(x: 0, y: 0, width: 80, height: 20), ring: .rounded(40), outset: .zero)

        XCTAssertEqual(outline.radii, radii(top: 10, bottom: 10))
    }

    // MARK: - Glide

    func testTheRingGoesFromOneRowToTheNextAndChangesShapeOnTheWay() throws {
        let (first, middle) = (try XCTUnwrap(row(0)), try XCTUnwrap(row(1)))
        let (firstID, middleID) = (ControllerFocusTargetID(), ControllerFocusTargetID())
        var glide = ControllerFocusRingGlide()

        XCTAssertEqual(glide.outline(on: first, of: firstID, in: scope, at: 0, isInstant: false), first)
        let start = glide.outline(on: middle, of: middleID, in: scope, at: 0.01, isInstant: false)
        let between = glide.outline(on: middle, of: middleID, in: scope, at: 0.08, isInstant: false)
        let end = glide.outline(on: middle, of: middleID, in: scope, at: 2, isInstant: false)

        XCTAssertEqual(start.frame.minY, first.frame.minY, accuracy: 0.01)
        XCTAssertEqual(start.radii.topLeading, 12, accuracy: 0.01)
        XCTAssertGreaterThan(between.frame.minY, first.frame.minY + 1)
        XCTAssertLessThan(between.frame.minY, middle.frame.minY - 1)
        XCTAssertGreaterThan(between.radii.topLeading, 0)
        XCTAssertLessThan(between.radii.topLeading, 12)
        XCTAssertEqual(end, middle)
    }

    func testTheRingEndsOnAControlThatMovesOnTheWay() throws {
        let (first, middle) = (try XCTUnwrap(row(0)), try XCTUnwrap(row(1)))
        var moved = middle
        moved.frame.origin.y -= 400
        let middleID = ControllerFocusTargetID()
        var glide = ControllerFocusRingGlide()

        _ = glide.outline(on: first, of: ControllerFocusTargetID(), in: scope, at: 0, isInstant: false)
        _ = glide.outline(on: middle, of: middleID, in: scope, at: 0.01, isInstant: false)

        XCTAssertEqual(
            glide.outline(on: moved, of: middleID, in: scope, at: 2, isInstant: false), moved)
    }

    func testTheRingDoesNotGlideWithReducedMotionInAnotherSheetOrAfterATouch() throws {
        let (first, middle) = (try XCTUnwrap(row(0)), try XCTUnwrap(row(1)))
        func next(
            in nextScope: ControllerFocusScopeID, at time: TimeInterval, isInstant: Bool
        ) -> ControllerFocusOutline {
            var glide = ControllerFocusRingGlide()
            _ = glide.outline(
                on: first, of: ControllerFocusTargetID(), in: scope, at: 0, isInstant: false)
            return glide.outline(
                on: middle, of: ControllerFocusTargetID(), in: nextScope, at: time, isInstant: isInstant)
        }

        XCTAssertEqual(next(in: scope, at: 0.01, isInstant: true), middle)
        XCTAssertEqual(next(in: ControllerFocusScopeID(), at: 0.01, isInstant: false), middle)
        XCTAssertEqual(next(in: scope, at: 5, isInstant: false), middle)
    }

    func testReducedMotionEndsAGlideOnItsWay() throws {
        let (first, middle) = (try XCTUnwrap(row(0)), try XCTUnwrap(row(1)))
        let middleID = ControllerFocusTargetID()
        var glide = ControllerFocusRingGlide()

        _ = glide.outline(on: first, of: ControllerFocusTargetID(), in: scope, at: 0, isInstant: false)
        _ = glide.outline(on: middle, of: middleID, in: scope, at: 0.01, isInstant: false)

        XCTAssertEqual(
            glide.outline(on: middle, of: middleID, in: scope, at: 0.05, isInstant: true), middle)
        XCTAssertEqual(
            glide.outline(on: middle, of: middleID, in: scope, at: 0.06, isInstant: false), middle)
    }

    // MARK: - Helpers

    /// One of the three rows of the card.
    private func row(_ index: Int) -> ControllerFocusOutline? {
        ControllerFocusOutline(
            row: CGRect(x: 20, y: 100 + 50 * CGFloat(index), width: 300, height: 50), in: card, radius: 12)
    }

    private func radii(top: CGFloat, bottom: CGFloat) -> RectangleCornerRadii {
        RectangleCornerRadii(
            topLeading: top, bottomLeading: bottom, bottomTrailing: bottom, topTrailing: top)
    }
}
