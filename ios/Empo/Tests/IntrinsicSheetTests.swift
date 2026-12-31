// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Mateo M. Additional terms apply: see ADDITIONAL-TERMS.md.

import SwiftUI
import XCTest

@testable import Empo

@MainActor
final class IntrinsicSheetTests: ControllerFocusTestCase {
    func testASheetThatChangesHeightMatchesOneThatOpensAtThatHeight() async throws {
        let short = try await sheetHeight(openedAt: 80)
        let changed = try await sheetHeight(openedAt: 240, changedTo: 80)
        XCTAssertEqual(changed, short, accuracy: 1)
    }

    func testASheetThatOpensTallerThanTheScreenShrinksToItsNewHeight() async throws {
        let short = try await sheetHeight(openedAt: 80)
        let changed = try await sheetHeight(openedAt: 4000, changedTo: 80)
        XCTAssertEqual(changed, short, accuracy: 1)
    }

    private func sheetHeight(
        openedAt first: CGFloat, changedTo second: CGFloat? = nil
    ) async throws -> CGFloat {
        let model = HeightModel(height: first)
        window.rootViewController = UIHostingController(rootView: HeightHost(model: model))
        window.makeKeyAndVisible()
        model.isOpen = true
        try await waitUntil { presented.map { !$0.isBeingPresented } ?? false }
        try await waitUntil { abs(frameHeight - first) < 200 || first > 1000 }
        if let second {
            model.height = second
            try await waitUntil { abs(frameHeight - second) < 200 }
        }
        try await Task.sleep(for: .milliseconds(600))
        return frameHeight
    }

    private var presented: UIViewController? { window.rootViewController?.presentedViewController }

    private var frameHeight: CGFloat {
        presented?.sheetPresentationController?.presentedView?.frame.height ?? 0
    }
}

@MainActor
@Observable
private final class HeightModel {
    var isOpen = false
    var height: CGFloat

    init(height: CGFloat) { self.height = height }
}

private struct HeightHost: View {
    @Bindable var model: HeightModel

    var body: some View {
        Color.clear.empoSheet(isPresented: $model.isOpen) {
            StandardSheet(title: "Sheet" as String) {
                Color.clear.frame(height: model.height)
            }
        }
    }
}
