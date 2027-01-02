// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Mateo M. Additional terms apply: see ADDITIONAL-TERMS.md.

import AppKit
import SwiftUI

typealias PlatformApplication = NSApplication
typealias PlatformView = NSView
typealias PlatformWindow = NSWindow

/// The view that places a target or a scope on screen.
struct ControllerFocusAnchor: NSViewRepresentable {
    let attach: (NSView) -> Void

    func makeNSView(context: Context) -> NSView {
        let view = AnchorView()
        view.attach = attach
        view.setAccessibilityElement(false)
        return view
    }

    func updateNSView(_ view: NSView, context: Context) {}
}

private final class AnchorView: NSView {
    var attach: ((NSView) -> Void)?

    override var isFlipped: Bool { true }

    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    override func viewDidMoveToWindow() {
        guard let window else { return }
        // SwiftUI can replace the view of a row, and still updates the old
        // one after it makes the new one. Only the new one comes into the
        // window.
        attach?(self)
        // An open SwiftUI sheet makes AppKit ignore quit, and nothing tells
        // the user why. Each sheet has a scope, so this reaches all of them.
        window.preventsApplicationTerminationWhenModal = false
    }
}

/// An animated scroll of the engine, and where it ends.
struct ControllerFocusScroll {
    weak var scrollView: NSScrollView?
    let offset: CGPoint

    @MainActor var remaining: CGPoint {
        guard let origin = scrollView?.contentView.bounds.origin else { return .zero }
        return CGPoint(x: offset.x - origin.x, y: offset.y - origin.y)
    }

    @MainActor var isDone: Bool { scrollView == nil || animation.isDone }

    fileprivate let animation = Animation()

    /// Rows that go away can keep the scroll from its offset, so only the
    /// animation knows its end.
    fileprivate final class Animation: Sendable {
        @MainActor var isDone = false
    }
}

/// The AppKit side of controller focus. SwiftUI's scroll views, lists and
/// tables are AppKit views, and a target's anchor view sits inside them.
@MainActor
enum ControllerFocusPlatform {
    static var reducesMotion: Bool { NSWorkspace.shared.accessibilityDisplayShouldReduceMotion }

    /// The toolbar covers the page, and in full screen it is a window of its
    /// own, so its buttons draw their ring themselves.
    static func drawsRingOverPage(_ target: ControllerFocusTarget) -> Bool {
        target.anchor.map { !isInToolbar($0) } ?? false
    }

    /// The room kept between a revealed target and the edge of its
    /// scroll view, past the focus ring.
    private static let revealMargin = Spacing.xl + ControllerFocusRing.outset

    /// How much of the visible height one scroll step moves, so the rows
    /// that were at the edge stay in view.
    private static let stepFraction: CGFloat = 0.6

    /// In screen coordinates, because the toolbar of a full-screen window
    /// is in a window of its own. AppKit's y axis grows up.
    static func frame(of rect: CGRect, in view: NSView, of window: NSWindow) -> CGRect {
        let frame = window.convertToScreen(view.convert(rect, to: nil))
        return CGRect(x: frame.minX, y: -frame.maxY, width: frame.width, height: frame.height)
    }

    /// Returns the scrolls it started.
    static func reveal(_ target: ControllerFocusTarget) -> [ControllerFocusScroll] {
        guard let anchor = target.anchor, anchor.window != nil else { return [] }
        var scrolls: [ControllerFocusScroll] = []
        let ringed = listRow(around: anchor)?.frame ?? anchor.bounds
        // An inner scroll moves the target in every outer scroll view.
        var shift = CGPoint.zero
        for scrollView in scrollViews(around: anchor) {
            let clip = scrollView.contentView
            let rect = anchor.convert(ringed, to: clip)
                .offsetBy(dx: -shift.x, dy: -shift.y)
                .insetBy(dx: -revealMargin, dy: -revealMargin)
            let offset = clamped(offset(revealing: rect, in: scrollView), in: scrollView)
            guard offset != clip.bounds.origin else { continue }
            shift.x += offset.x - clip.bounds.origin.x
            shift.y += offset.y - clip.bounds.origin.y
            scrolls.append(scroll(scrollView, to: offset))
        }
        return scrolls
    }

    /// The ring of the only control of a row, in the space of the anchor. It
    /// goes around the row and not around the control's text. Nil for a
    /// control with no margin in its row.
    static func listRow(around anchor: NSView) -> ControllerFocusOutline? {
        guard let (row, view, outline) = tableRow(around: anchor) ?? formRow(around: anchor),
            ControllerFocus.shared.isOnlyTarget(anchor, in: row, of: view),
            outline.frame.minX < anchor.bounds.minX, outline.frame.maxX > anchor.bounds.maxX
        else { return nil }
        return outline
    }

    private typealias Row = (row: CGRect, view: NSView, outline: ControllerFocusOutline)

    private static func tableRow(around anchor: NSView) -> Row? {
        let ancestors = sequence(first: anchor, next: \.superview)
        guard let row = ancestors.lazy.compactMap({ $0 as? NSTableRowView }).first,
            let table = ancestors.lazy.compactMap({ $0 as? NSTableView }).first
        else { return nil }
        // AppKit has no property for the shape that it fills in the
        // selected row.
        let isInset = table.effectiveStyle == .inset || table.effectiveStyle == .sourceList
        let selection = row.bounds.insetBy(dx: isInset ? 10 : 0, dy: 0)
        return (
            row.bounds, row,
            ControllerFocusOutline(
                around: anchor.convert(selection, from: row), ring: .rounded(isInset ? 8 : 0), outset: .zero)
        )
    }

    /// SwiftUI gives each control of a grouped form a parent with the frame
    /// and the corners of the whole card, and each row a view as wide as the
    /// card. Without them, the ring goes around the control.
    private static func formRow(around anchor: NSView) -> Row? {
        let ancestors = sequence(first: anchor, next: \.superview).prefix { !($0 is NSScrollView) }
        guard let card = ancestors.first(where: { ($0.layer?.cornerRadius ?? 0) > 0 }),
            let radius = card.layer?.cornerRadius, let form = card.superview
        else { return nil }
        let frame = anchor.convert(anchor.bounds, to: form)
        let row = form.subviews.lazy
            .filter { $0.frame == card.frame }
            .flatMap(\.subviews)
            .map { $0.convert($0.bounds, to: form) }
            .filter { abs($0.width - card.frame.width) < 1 && $0.contains(frame) }
            .min { $0.height < $1.height }
        guard let row,
            let outline = ControllerFocusOutline(
                row: anchor.convert(row, from: form), in: anchor.convert(card.frame, from: form),
                radius: radius)
        else { return nil }
        return (row, form, outline)
    }

    /// The nearest scroll view around the target that can still move in
    /// `direction`.
    static func scrollView(
        around target: ControllerFocusTarget, thatMoves direction: ControllerFocusDirection
    ) -> NSScrollView? {
        target.anchor.flatMap { anchor in
            scrollViews(around: anchor).first { canMove($0, direction) }
        }
    }

    /// The largest scroll view on the page of `root` that can still move in
    /// `direction` and holds none of the anchors.
    static func scrollView(
        on root: NSView, without anchors: [NSView], thatMoves direction: ControllerFocusDirection
    ) -> NSScrollView? {
        descendants(of: root.window?.contentView ?? root)
            .compactMap { $0 as? NSScrollView }
            .filter { scrollView in
                !scrollView.isHiddenOrHasHiddenAncestor && canMove(scrollView, direction)
                    && !anchors.contains { $0.isDescendant(of: scrollView) }
            }
            .max { $0.bounds.width * $0.bounds.height < $1.bounds.width * $1.bounds.height }
    }

    static func step(
        _ scrollView: NSScrollView, _ direction: ControllerFocusDirection
    ) -> ControllerFocusScroll {
        scroll(scrollView, to: stepOffset(scrollView, direction))
    }

    /// The target shows inside the window and inside the visible part of
    /// each scroll view around it.
    static func isOnScreen(_ target: ControllerFocusTarget) -> Bool {
        guard let anchor = target.anchor, let window = anchor.window else { return false }
        let frame = anchor.convert(anchor.bounds, to: nil)
        let bounds = CGRect(origin: .zero, size: window.frame.size)
        let visible = scrollViews(around: anchor).reduce(bounds) { visible, scrollView in
            visible.intersection(
                scrollView.contentView.convert(visibleRect(of: scrollView), to: nil))
        }
        return frame.intersects(visible)
    }

    /// The window around the view. Each page of a navigation stack is a
    /// scope of its own.
    static func frontPage(of view: NSView) -> AnyObject? {
        view.isHiddenOrHasHiddenAncestor ? nil : view.window
    }

    /// SwiftUI puts its own Back button there, in the scope of the page
    /// under the pushed one.
    static func isInToolbar(_ view: NSView) -> Bool {
        guard let window = view.window, let content = window.contentView else { return false }
        if !view.isDescendant(of: content) { return true }
        // In full screen, the toolbar is the content of a window of its own.
        let items = window.parent?.toolbar?.items ?? []
        return items.contains { $0.view.map(view.isDescendant) ?? false }
    }

    static func topPresentationCanDismiss(in window: NSWindow?) -> Bool { true }

    static func isInFront(_ view: NSView?, in window: NSWindow) -> Bool {
        view?.window === window && window.attachedSheet == nil
    }

    static func closeSheet(over view: NSView) {
        guard let window = view.window, let sheet = window.attachedSheet else { return }
        window.endSheet(sheet)
    }

    /// The system draws the window that picks a file, so B can only close it.
    static func closeSystemScreen(in window: NSWindow?) -> Bool {
        guard let panel = window as? NSSavePanel else { return false }
        panel.cancel(nil)
        return true
    }

    static func isOpening(in window: NSWindow?) -> Bool { false }

    /// Takes the cursor out of a text field. Any other view keeps the
    /// keyboard, because nothing gives it back when a sheet closes.
    static func closeSystemKeyboard(in window: NSWindow? = NSApp.keyWindow) {
        guard let window, window.firstResponder is NSText else { return }
        window.makeFirstResponder(nil)
    }

    private static func scroll(_ scrollView: NSScrollView, to offset: CGPoint) -> ControllerFocusScroll {
        let scroll = ControllerFocusScroll(scrollView: scrollView, offset: offset)
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.25
            context.timingFunction = CAMediaTimingFunction(name: .easeOut)
            scrollView.contentView.animator().setBoundsOrigin(offset)
            scrollView.reflectScrolledClipView(scrollView.contentView)
        } completionHandler: { [animation = scroll.animation] in
            MainActor.assumeIsolated { animation.isDone = true }
        }
        return scroll
    }

    private static func canMove(_ scrollView: NSScrollView, _ direction: ControllerFocusDirection) -> Bool {
        let origin = scrollView.contentView.bounds.origin
        let step = stepOffset(scrollView, direction)
        return abs(step.x - origin.x) >= 1 || abs(step.y - origin.y) >= 1
    }

    private static func stepOffset(
        _ scrollView: NSScrollView, _ direction: ControllerFocusDirection
    ) -> CGPoint {
        let visible = visibleRect(of: scrollView)
        let origin = scrollView.contentView.bounds.origin
        var offset = origin
        switch direction {
        case .up: offset.y -= visible.height * stepFraction
        case .down: offset.y += visible.height * stepFraction
        case .left: offset.x -= visible.width * stepFraction
        case .right: offset.x += visible.width * stepFraction
        }
        let end = clamped(offset, in: scrollView)
        switch direction {
        case .up, .down: return CGPoint(x: origin.x, y: end.y)
        case .left, .right: return CGPoint(x: end.x, y: origin.y)
        }
    }

    private static func descendants(of view: NSView) -> [NSView] {
        view.subviews.flatMap { [$0] + descendants(of: $0) }
    }

    /// The innermost first.
    static func scrollViews(around view: NSView) -> [NSScrollView] {
        sequence(first: view.superview) { $0?.superview }.compactMap { $0 as? NSScrollView }
    }

    /// The part that the toolbar does not cover, in the clip view's
    /// coordinates. SwiftUI's scrolled content is flipped.
    private static func visibleRect(of scrollView: NSScrollView) -> CGRect {
        let bounds = scrollView.contentView.bounds
        let insets = scrollView.contentInsets
        return CGRect(
            x: bounds.minX + insets.left, y: bounds.minY + insets.top,
            width: bounds.width - insets.left - insets.right,
            height: bounds.height - insets.top - insets.bottom)
    }

    private static func offset(revealing rect: CGRect, in scrollView: NSScrollView) -> CGPoint {
        let visible = visibleRect(of: scrollView)
        var offset = scrollView.contentView.bounds.origin
        if rect.height > visible.height || rect.minY < visible.minY {
            offset.y += rect.minY - visible.minY
        } else if rect.maxY > visible.maxY {
            offset.y += rect.maxY - visible.maxY
        }
        if rect.width > visible.width || rect.minX < visible.minX {
            offset.x += rect.minX - visible.minX
        } else if rect.maxX > visible.maxX {
            offset.x += rect.maxX - visible.maxX
        }
        return offset
    }

    private static func clamped(_ offset: CGPoint, in scrollView: NSScrollView) -> CGPoint {
        let clip = scrollView.contentView
        return clip.constrainBoundsRect(CGRect(origin: offset, size: clip.bounds.size)).origin
    }
}

struct ControllerFocusToolbarRing: View {
    let target: ControllerFocusTarget

    var body: some View {
        if let anchor = target.anchor, ControllerFocusPlatform.isInToolbar(anchor) {
            GeometryReader { geometry in
                let outline = ControllerFocusOutline(
                    around: CGRect(origin: .zero, size: geometry.size), ring: .capsule,
                    outset: target.ringOutset)
                ControllerFocusRingView(
                    radii: outline.radii, color: target.ringColor, more: target.more.map { _ in .corner }
                )
                .frame(width: outline.frame.width, height: outline.frame.height)
                .offset(x: outline.frame.minX, y: outline.frame.minY)
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
    }
}
