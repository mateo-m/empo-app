// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Mateo M. Additional terms apply: see ADDITIONAL-TERMS.md.

import SwiftUI
import XCTest

@testable import Empo

final class ControllerFocusRingFadeTests: ControllerFocusTestCase {

    func testARingThatComesBackAtAnotherControlDoesNotSlideThere() async throws {
        let scope = ControllerFocusScopeID()
        window.rootViewController = UIHostingController(
            rootView: ControllerFocusRingOverlay(scope: scope).background(.white).ignoresSafeArea())
        window.makeKeyAndVisible()
        defer { focus.ring.value = nil }

        focus.ring.value = look(in: scope, y: 100)
        try await Task.sleep(for: .milliseconds(500))
        XCTAssertEqual(try ringTop(), 100, accuracy: 2)

        focus.ring.value = nil
        try await Task.sleep(for: .milliseconds(60))
        focus.ring.value = look(in: scope, y: 500)
        try await Task.sleep(for: .milliseconds(60))
        XCTAssertEqual(try ringTop(), 500, accuracy: 2)
    }

    func testARingHiddenOnItsWayComesBackOnTheControl() async throws {
        try await show(
            VStack(spacing: 300) {
                Button(String("Top")) {}
                Button(String("Bottom")) {}
            })
        focus.handle(.move(.down))
        try await Task.sleep(for: .milliseconds(30))
        focus.deactivate()
        focus.handle(.move(.down))
        let back = try XCTUnwrap(focus.ring.value).outline
        try await Task.sleep(for: .seconds(1))
        focus.tick()
        XCTAssertEqual(focus.ring.value?.outline, back)
    }

    private func look(in scope: ControllerFocusScopeID, y: CGFloat) -> ControllerFocusRingLook {
        ControllerFocusRingLook(
            scope: scope,
            outline: ControllerFocusOutline(
                around: CGRect(x: 50, y: y, width: 200, height: 60), ring: .rounded(0), outset: .zero),
            color: .black, more: nil)
    }

    /// The first dark pixel of a column through the ring, as drawn now.
    private func ringTop() throws -> CGFloat {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let image = UIGraphicsImageRenderer(bounds: window.bounds, format: format).image { _ in
            window.drawHierarchy(in: window.bounds, afterScreenUpdates: false)
        }
        let height = Int(window.bounds.height)
        var pixels = [UInt8](repeating: 0, count: height)
        let context = try XCTUnwrap(
            CGContext(
                data: &pixels, width: 1, height: height, bitsPerComponent: 8, bytesPerRow: 1,
                space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue))
        context.draw(
            try XCTUnwrap(image.cgImage),
            in: CGRect(x: -150, y: 0, width: window.bounds.width, height: window.bounds.height))
        return CGFloat(try XCTUnwrap(pixels.firstIndex { $0 < 245 }))
    }
}
