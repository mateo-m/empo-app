// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Mateo M. Additional terms apply: see ADDITIONAL-TERMS.md.

import XCTest

@testable import Empo

@MainActor
final class CoreOpenFailureTests: XCTestCase {
    func testACoreThatDoesNotOpenStopsTheStartWithAMessage() throws {
        let core = MvmzCore()
        let missing = try XCTUnwrap(Bundle.main.privateFrameworksURL)
            .appendingPathComponent("Missing.framework")
            .appendingPathComponent("Missing")

        XCTAssertThrowsError(try EngineSessionCoordinator.shared.openCore(core, binary: missing)) { error in
            XCTAssertTrue(
                error.localizedDescription.contains(core.displayName),
                "the message does not name the core: \(error.localizedDescription)")
        }
    }
}
