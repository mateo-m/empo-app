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
        view.setAccessibilityElement(false)
        attach(view)
        return view
    }

    func updateNSView(_ view: NSView, context: Context) {
        attach(view)
    }
}

private final class AnchorView: NSView {
    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    /// An open SwiftUI sheet makes AppKit ignore quit, and nothing tells
    /// the user why. Each sheet has a scope, so this reaches all of them.
    override func viewDidMoveToWindow() {
        window?.preventsApplicationTerminationWhenModal = false
    }
}

/// An animated scroll of the engine, and where it ends.
struct ControllerFocusScroll {
    weak var scrollView: NSScrollView?
    let offset: CGPoint

    @MainActor var isDone: Bool {
        guard let origin = scrollView?.contentView.bounds.origin else { return true }
        return abs(origin.x - offset.x) < 0.5 && abs(origin.y - offset.y) < 0.5
    }
}

/// The AppKit side of controller focus. SwiftUI's scroll views, lists and
/// tables are AppKit views, and a target's anchor view sits inside them.
@MainActor
enum ControllerFocusPlatform {
    /// The room kept between a revealed target and the edge of its
    /// scroll view, past the focus ring.
    private static let revealMargin = Spacing.xl + ControllerFocusRing.outset

    /// How much of the visible height one scroll step moves, so the rows
    /// that were at the edge stay in view.
    private static let stepFraction: CGFloat = 0.6

    /// In screen coordinates, because the toolbar of a full-screen window
    /// is in a window of its own. AppKit's y axis grows up.
    static func frame(of view: NSView, in window: NSWindow) -> CGRect {
        let frame = window.convertToScreen(view.convert(view.bounds, to: nil))
        return CGRect(x: frame.minX, y: -frame.maxY, width: frame.width, height: frame.height)
    }

    /// Returns the scrolls it started.
    static func reveal(_ target: ControllerFocusTarget) -> [ControllerFocusScroll] {
        guard let anchor = target.anchor, anchor.window != nil else { return [] }
        var scrolls: [ControllerFocusScroll] = []
        // An inner scroll moves the target in every outer scroll view.
        var shift = CGPoint.zero
        for scrollView in scrollViews(around: anchor) {
            let clip = scrollView.contentView
            let rect = anchor.convert(anchor.bounds, to: clip)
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
    /// under the pushed one. In full screen, the toolbar is a window of its
    /// own.
    static func isInToolbar(_ view: NSView) -> Bool {
        guard let content = view.window?.contentView else { return false }
        return !view.isDescendant(of: content)
    }

    static func topPresentationCanDismiss(in window: NSWindow?) -> Bool { true }

    static func isInFront(_ view: NSView?, in window: NSWindow) -> Bool {
        view?.window === window && window.attachedSheet == nil
    }

    static func closeSheet(over view: NSView) {
        guard let window = view.window, let sheet = window.attachedSheet else { return }
        window.endSheet(sheet)
    }

    static func isOpening(in window: NSWindow?) -> Bool { false }

    /// Takes the cursor out of a text field. Any other view keeps the
    /// keyboard, because nothing gives it back when a sheet closes.
    static func closeSystemKeyboard(in window: NSWindow? = NSApp.keyWindow) {
        guard let window, window.firstResponder is NSText else { return }
        window.makeFirstResponder(nil)
    }

    private static func scroll(_ scrollView: NSScrollView, to offset: CGPoint) -> ControllerFocusScroll {
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.25
            context.timingFunction = CAMediaTimingFunction(name: .easeOut)
            scrollView.contentView.animator().setBoundsOrigin(offset)
            scrollView.reflectScrolledClipView(scrollView.contentView)
        }
        return ControllerFocusScroll(scrollView: scrollView, offset: offset)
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
