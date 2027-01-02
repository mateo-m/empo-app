// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Mateo M. Additional terms apply: see ADDITIONAL-TERMS.md.

import SwiftUI

/// The main color of a game's cover, in linear light.
struct CoverColor: Equatable {
    var rgb: SIMD3<Float>

    private static let hueCount = 24
    private static let sampleSide = 32
    /// A cover with less color than this is gray to the eye.
    private static let leastColor: Float = 0.01

    /// Nil for a cover with no clear color.
    init?(of image: CGImage) {
        var pixels = [UInt8](repeating: 0, count: Self.sampleSide * Self.sampleSide * 4)
        guard let space = CGColorSpace(name: CGColorSpace.sRGB),
            let context = CGContext(
                data: &pixels, width: Self.sampleSide, height: Self.sampleSide, bitsPerComponent: 8,
                bytesPerRow: Self.sampleSide * 4, space: space,
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        else { return nil }
        context.interpolationQuality = .medium
        context.draw(image, in: CGRect(x: 0, y: 0, width: Self.sampleSide, height: Self.sampleSide))

        // The average of all pixels is brown on most covers, so the pixels of
        // each hue count together and the strongest hue wins.
        var sums = [SIMD3<Float>](repeating: .zero, count: Self.hueCount)
        var weights = [Float](repeating: 0, count: Self.hueCount)
        for start in stride(from: 0, to: pixels.count, by: 4) where pixels[start + 3] > 127 {
            let alpha = Float(pixels[start + 3])
            let color =
                SIMD3(
                    Float(pixels[start]), Float(pixels[start + 1]), Float(pixels[start + 2])) / alpha
            let chroma = color.max() - color.min()
            guard chroma > 0 else { continue }
            let hue = Int(Self.hue(of: color, chroma: chroma) * Float(Self.hueCount)) % Self.hueCount
            // The square keeps pale and dark pixels from making the color dull.
            sums[hue] += color * chroma * chroma
            weights[hue] += chroma * chroma
        }
        func near(_ hue: Int) -> [Int] {
            [hue, (hue + 1) % Self.hueCount, (hue + Self.hueCount - 1) % Self.hueCount]
        }
        func weight(_ hue: Int) -> Float { near(hue).reduce(0) { $0 + weights[$1] } }
        guard weights.reduce(0, +) > Self.leastColor * Float(Self.sampleSide * Self.sampleSide),
            let strongest = weights.indices.max(by: { weight($0) < weight($1) })
        else { return nil }
        let average = near(strongest).reduce(.zero) { $0 + sums[$1] } / weight(strongest)
        rgb = SIMD3(Self.linear(average.x), Self.linear(average.y), Self.linear(average.z))
        rgb -= rgb.min() / 2
    }

    init(rgb: SIMD3<Float>) { self.rgb = rgb }

    var luminance: Float { (rgb * SIMD3(0.2126, 0.7152, 0.0722)).sum() }

    /// The same hue, and on a light page at least as clear as the brand ring.
    var onLight: CoverColor {
        CoverColor(rgb: rgb * min(1, 0.4 / max(luminance, .leastNormalMagnitude)))
    }

    /// The same hue with a contrast of 3 to 1 or more on a dark page.
    var onDark: CoverColor {
        let target: Float = 0.2
        guard luminance < target else { return self }
        // Full brightness first, and then white, which keeps more color.
        let scale = min(
            target / max(luminance, .leastNormalMagnitude), 1 / max(rgb.max(), .leastNormalMagnitude))
        let bright = CoverColor(rgb: rgb * scale)
        let white = max(0, (target - bright.luminance) / (1 - bright.luminance))
        return CoverColor(rgb: bright.rgb + (SIMD3(repeating: 1) - bright.rgb) * white)
    }

    private static func hue(of color: SIMD3<Float>, chroma: Float) -> Float {
        let sixth =
            if color.x == color.max() {
                (color.y - color.z) / chroma + 6
            } else if color.y == color.max() {
                (color.z - color.x) / chroma + 2
            } else {
                (color.x - color.y) / chroma + 4
            }
        return (sixth / 6).truncatingRemainder(dividingBy: 1)
    }

    private static func linear(_ value: Float) -> Float {
        value <= 0.04045 ? value / 12.92 : pow((value + 0.055) / 1.055, 2.4)
    }

    fileprivate var color: Color {
        Color(.sRGBLinear, red: Double(rgb.x), green: Double(rgb.y), blue: Double(rgb.z))
    }
}

extension View {
    /// The controller ring of this game takes the main color of its cover.
    func controllerFocusRingColor(ofCoverOf game: GameEntry) -> some View {
        modifier(CoverRingColorModifier(path: game.artworkPath, revision: game.artworkRevision))
    }
}

private struct CoverRingColorModifier: ViewModifier {
    let path: String?
    let revision: Int
    @Environment(\.colorScheme) private var colorScheme
    @State private var loaded: (key: String, color: CoverColor?)?

    /// A lazy grid makes its cards again in a scroll, and the ring must not
    /// start orange on each of them.
    @MainActor private static var known: [String: CoverColor?] = [:]

    /// The generation is new when another game gets the same path.
    private var key: String {
        let generation = path.map(ImageCache.shared.generation) ?? 0
        return "\(generation)|\(revision)|\(path ?? "")"
    }

    private var color: Color {
        let cover = loaded?.key == key ? loaded?.color : Self.known[key].flatMap { $0 }
        guard let cover else { return .brand }
        return (colorScheme == .dark ? cover.onDark : cover.onLight).color
    }

    func body(content: Content) -> some View {
        content
            .controllerFocusRingColor(color)
            .task(id: ControllerFocus.shared.isActive ? key : nil) {
                guard ControllerFocus.shared.isActive, let path, Self.known[key] == nil else { return }
                let key = key
                guard
                    let image = await ImageCache.shared.thumbnail(
                        for: path, maxPixelSize: ImageCache.PixelBudget.cell)
                else { return }
                let cover = await Task.detached { image.cgImage.flatMap(CoverColor.init(of:)) }.value
                Self.known[key] = .some(cover)
                loaded = (key, cover)
            }
    }
}
