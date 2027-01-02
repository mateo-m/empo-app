// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Mateo M. Additional terms apply: see ADDITIONAL-TERMS.md.

import SwiftUI
import XCTest

@testable import Empo

final class CoverColorTests: XCTestCase {

    func testAClearColorWinsOverALargerGrayPart() throws {
        let cover = try XCTUnwrap(
            CoverColor(
                of: image(
                    CGColor(gray: 0.3, alpha: 1), with: CGColor(srgbRed: 0.1, green: 0.3, blue: 0.9, alpha: 1)
                )))
        XCTAssertGreaterThan(cover.rgb.z, cover.rgb.x * 5)
        XCTAssertGreaterThan(cover.rgb.z, cover.rgb.y * 5)
    }

    func testAGrayCoverHasNoColor() throws {
        XCTAssertNil(
            CoverColor(of: try image(CGColor(gray: 0.2, alpha: 1), with: CGColor(gray: 0.9, alpha: 1))))
    }

    func testTheColorShowsOnALightAndOnADarkPage() {
        for rgb in [SIMD3<Float>(0, 0, 0.01), [0, 0, 1], [1, 1, 0], [0.9, 0.9, 0.95], [0.2, 0, 0]] {
            let color = CoverColor(rgb: rgb)
            // The darkest light page is the gray of a grouped list.
            XCTAssertGreaterThanOrEqual(0.94 / (color.onLight.luminance + 0.05), 3, "\(rgb)")
            XCTAssertGreaterThanOrEqual((color.onDark.luminance + 0.05) / 0.062, 2.99, "\(rgb)")
            XCTAssertLessThanOrEqual(color.onDark.rgb.max(), 1.001, "\(rgb)")
        }
    }

    func testTheOrangeRingShowsOnALightPage() {
        var environment = EnvironmentValues()
        environment.colorScheme = .light
        let ring = Color.focusRing.resolve(in: environment)
        let color = CoverColor(rgb: [ring.linearRed, ring.linearGreen, ring.linearBlue])
        XCTAssertGreaterThanOrEqual(0.94 / (color.luminance + 0.05), 3)
    }

    /// `color` covers the right quarter.
    private func image(_ background: CGColor, with color: CGColor) throws -> CGImage {
        let context = try XCTUnwrap(
            CGContext(
                data: nil, width: 64, height: 64, bitsPerComponent: 8, bytesPerRow: 0,
                space: XCTUnwrap(CGColorSpace(name: CGColorSpace.sRGB)),
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        context.setFillColor(background)
        context.fill(CGRect(x: 0, y: 0, width: 64, height: 64))
        context.setFillColor(color)
        context.fill(CGRect(x: 48, y: 0, width: 16, height: 64))
        return try XCTUnwrap(context.makeImage())
    }
}
