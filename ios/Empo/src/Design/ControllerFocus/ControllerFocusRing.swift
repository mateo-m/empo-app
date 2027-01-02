// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Mateo M. Additional terms apply: see ADDITIONAL-TERMS.md.

import SwiftUI

/// The shape of a control, which its focus ring follows: capsules for
/// buttons, circles for icon buttons, rounded rectangles for cards.
enum ControllerFocusRing {
    case capsule
    case circle
    case rounded(CGFloat)
    /// The system's button on macOS, which keeps its own ring in a row.
    case bezel

    static let card = ControllerFocusRing.rounded(Radius.md)

    /// How far the ring sits outside the control.
    static let outset: CGFloat = 6
    static let lineWidth: CGFloat = 3

    fileprivate static let bezelRadius: CGFloat = 6
}

/// The line that the ring draws: a rect and the radius of each of its
/// corners.
struct ControllerFocusOutline: Equatable, Animatable {
    var frame: CGRect
    var radii: RectangleCornerRadii

    var animatableData: AnimatablePair<CGRect.AnimatableData, RectangleCornerRadii.AnimatableData> {
        get { AnimatablePair(frame.animatableData, radii.animatableData) }
        set {
            frame.animatableData = newValue.first
            radii.animatableData = newValue.second
        }
    }

    init(frame: CGRect, radii: RectangleCornerRadii) {
        self.frame = frame
        self.radii = radii
    }

    /// Goes around a control of `ring`'s shape.
    init(around control: CGRect, ring: ControllerFocusRing, outset: CGSize) {
        frame = control.insetBy(dx: -outset.width, dy: -outset.height)
        let half = min(frame.width, frame.height) / 2
        let radius =
            switch ring {
            case .capsule, .circle: half
            case .rounded(let radius): min(radius + outset.width, half)
            case .bezel: min(ControllerFocusRing.bezelRadius + outset.width, half)
            }
        radii = RectangleCornerRadii(
            topLeading: radius, bottomLeading: radius, bottomTrailing: radius, topTrailing: radius)
    }

    /// Fills a row of a card. Only the corners that the row shares with the
    /// card are round. Nil for a control that is not as wide as the card.
    init?(row: CGRect, in card: CGRect, radius: CGFloat) {
        func meets(_ a: CGFloat, _ b: CGFloat) -> Bool { abs(a - b) < 1 }
        guard meets(row.minX, card.minX), meets(row.maxX, card.maxX) else { return nil }
        let top = meets(row.minY, card.minY) ? radius : 0
        let bottom = meets(row.maxY, card.maxY) ? radius : 0
        frame = row
        radii = RectangleCornerRadii(
            topLeading: top, bottomLeading: bottom, bottomTrailing: bottom, topTrailing: top)
    }
}

extension CGSize {
    /// The same distance on all sides.
    init(around outset: CGFloat) { self.init(width: outset, height: outset) }
}

/// Takes the ring from one control to the next. The ring ends on the
/// control also when that moves on the way, such as in a scroll.
struct ControllerFocusRingGlide {
    private static let spring = Motion.focusRing
    /// A page that changes its content can leave the focus with no control
    /// for a moment.
    private static let longestGap: TimeInterval = 0.2

    private var place: (target: ControllerFocusTargetID, scope: ControllerFocusScopeID)?
    private var last: (outline: ControllerFocusOutline, time: TimeInterval)?
    /// From the control to where the ring was when it left.
    private var distance = ControllerFocusOutline.AnimatableData.zero
    private var launchVelocity = ControllerFocusOutline.AnimatableData.zero
    private var start: TimeInterval = 0

    mutating func outline(
        on control: ControllerFocusOutline, of target: ControllerFocusTargetID,
        in scope: ControllerFocusScopeID, at now: TimeInterval, isInstant: Bool
    ) -> ControllerFocusOutline {
        if place?.target != target {
            if let last, place?.scope == scope, now - last.time < Self.longestGap {
                launchVelocity = velocity(at: now)
                distance = last.outline.animatableData - control.animatableData
            } else {
                launchVelocity = .zero
                distance = .zero
            }
            start = now
            place = (target, scope)
        }
        if isInstant || now - start > Self.spring.settlingDuration { distance = .zero }
        var outline = control
        if distance != .zero {
            outline.animatableData +=
                distance
                + Self.spring.value(
                    target: .zero - distance, initialVelocity: launchVelocity, time: now - start)
        }
        last = (outline, now)
        return outline
    }

    private func velocity(at now: TimeInterval) -> ControllerFocusOutline.AnimatableData {
        guard distance != .zero else { return .zero }
        return Self.spring.velocity(
            target: .zero - distance, initialVelocity: launchVelocity, time: now - start)
    }
}

/// A rounded container of rows. The ring of a row takes the corners that
/// the row shares with it.
@MainActor
final class ControllerFocusCard {
    fileprivate(set) weak var view: PlatformView?
    fileprivate(set) var radius: CGFloat = 0
}

extension EnvironmentValues {
    @Entry var controllerFocusCard: ControllerFocusCard?
}

extension View {
    /// For a rounded container whose rows fill its width.
    func controllerFocusCard(cornerRadius: CGFloat) -> some View {
        modifier(ControllerFocusCardModifier(radius: cornerRadius))
    }
}

private struct ControllerFocusCardModifier: ViewModifier {
    let radius: CGFloat
    @State private var card = ControllerFocusCard()

    func body(content: Content) -> some View {
        card.radius = radius
        return
            content
            .environment(\.controllerFocusCard, card)
            .background(ControllerFocusAnchor { card.view = $0 })
    }
}

/// What the ring shows now.
struct ControllerFocusRingLook: Equatable {
    let scope: ControllerFocusScopeID
    /// In the space of the scope.
    let outline: ControllerFocusOutline
    let color: Color
    let more: ControllerFocusMorePlace?
}

/// Where the ring shows that Y does something.
enum ControllerFocusMorePlace {
    case corner
    /// In a list row, which has other rows above and under it.
    case edge
}

/// Draws the ring over everything in a scope, so no list or bar cuts it
/// off.
struct ControllerFocusRingOverlay: View {
    let scope: ControllerFocusScopeID

    private var look: ControllerFocusRingLook? {
        ControllerFocus.shared.ring.value.flatMap { $0.scope == scope ? $0 : nil }
    }

    var body: some View {
        ZStack(alignment: .topLeading) {
            if let look {
                ControllerFocusRingView(radii: look.outline.radii, color: look.color, more: look.more)
                    .frame(width: look.outline.frame.width, height: look.outline.frame.height)
                    .offset(x: look.outline.frame.minX, y: look.outline.frame.minY)
                    // Only the fade, so a ring that comes back at another
                    // control does not slide there from the old one.
                    .transition(.opacity.animation(Motion.snappy))
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        // The outline is in screen coordinates.
        .environment(\.layoutDirection, .leftToRight)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

struct ControllerFocusRingView: View {
    let radii: RectangleCornerRadii
    let color: Color
    let more: ControllerFocusMorePlace?
    @Environment(\.self) private var environment

    var body: some View {
        UnevenRoundedRectangle(cornerRadii: radii)
            .strokeBorder(color, lineWidth: ControllerFocusRing.lineWidth)
            .overlay(alignment: more == .edge ? .trailing : .topTrailing) {
                if let more {
                    Image(systemName: ControllerFocus.shared.symbolName(of: .y))
                        .symbolVariant(.fill)
                        .symbolRenderingMode(.palette)
                        .foregroundStyle(glyphColor, color)
                        .font(.system(size: more == .edge ? 14 : 22, weight: .semibold))
                        // A switch or an arrow ends 16 points from the edge
                        // of a row.
                        .offset(more == .edge ? CGSize(width: 5, height: 0) : CGSize(width: 5, height: -5))
                }
            }
            .animation(.spring(Motion.focusRing), value: color)
    }

    private var glyphColor: Color {
        let ring = color.resolve(in: environment)
        let luminance = 0.2126 * ring.linearRed + 0.7152 * ring.linearGreen + 0.0722 * ring.linearBlue
        // White has a contrast of 3 to 1 up to here.
        return luminance > 0.3 ? .black : .white
    }
}
