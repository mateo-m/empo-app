// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Mateo M. Additional terms apply: see ADDITIONAL-TERMS.md.

import XCTest

@testable import Empo

@MainActor
final class StaggeredAppearanceTests: XCTestCase {
    private func delay(at index: Int, initialDelay: TimeInterval = 0) -> TimeInterval {
        StaggeredAppearance(index: index, trigger: UUID(), initialDelay: initialDelay).delay
    }

    func testTheFirstScreenAppearsOneRowAfterTheOther() {
        for index in 0..<18 {
            XCTAssertEqual(delay(at: index), Double(index) * 0.04, accuracy: 0.0001, "row \(index)")
        }
    }

    func testARowFarDownWaitsNoLongerThanTheFirstScreen() {
        let limit = delay(at: StaggeredAppearance.lastStaggeredIndex)
        for index in [19, 100, 500, 1000, 5000] {
            XCTAssertEqual(delay(at: index), limit, accuracy: 0.0001, "row \(index)")
        }
    }

    func testTheInitialDelayMovesTheWholeWave() {
        for index in [0, 5, 500] {
            XCTAssertEqual(
                delay(at: index, initialDelay: 0.15), delay(at: index) + 0.15, accuracy: 0.0001,
                "row \(index)")
        }
    }
}
