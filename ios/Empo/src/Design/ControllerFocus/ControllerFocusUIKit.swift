// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Mateo M. Additional terms apply: see ADDITIONAL-TERMS.md.

import UIKit

/// A scroll that a move started because no target lay in its direction.
struct ControllerFocusStepScroll {
    weak var scrollView: UIScrollView?
    let offset: CGPoint

    @MainActor var isDone: Bool {
        guard let scrollView else { return true }
        return abs(scrollView.contentOffset.x - offset.x) < 0.5
            && abs(scrollView.contentOffset.y - offset.y) < 0.5
    }
}

/// The UIKit side of controller focus. SwiftUI's scroll views, lists
/// and navigation stacks are UIKit views and controllers, and a target's
/// anchor view sits inside them.
@MainActor
enum ControllerFocusUIKit {
    /// The room kept between a revealed target and the edge of its
    /// scroll view, past the focus ring.
    private static let revealMargin = Spacing.xl + ControllerFocusRing.outset

    /// How much of the visible height one scroll step moves, so the rows
    /// that were at the edge stay in view.
    private static let stepFraction: CGFloat = 0.6

    static func reveal(_ target: ControllerFocusTarget) {
        guard let anchor = target.anchor, anchor.window != nil else { return }
        // An inner scroll moves the target in every outer scroll view.
        var shift = CGPoint.zero
        for scrollView in scrollViews(around: anchor) {
            let rect = anchor.convert(anchor.bounds, to: scrollView)
                .offsetBy(dx: -shift.x, dy: -shift.y)
                .insetBy(dx: -revealMargin, dy: -revealMargin)
            let offset = clamped(offset(revealing: rect, in: scrollView), in: scrollView)
            guard offset != scrollView.contentOffset else { continue }
            shift.x += offset.x - scrollView.contentOffset.x
            shift.y += offset.y - scrollView.contentOffset.y
            scrollView.setContentOffset(offset, animated: true)
        }
    }

    /// The nearest scroll view around the target that can still move in
    /// `direction`.
    static func scrollView(
        around target: ControllerFocusTarget, thatMoves direction: ControllerFocusDirection
    ) -> UIScrollView? {
        target.anchor.flatMap { anchor in
            scrollViews(around: anchor).first { canMove($0, direction) }
        }
    }

    /// The largest scroll view on the front page of `root` that can still
    /// move in `direction` and holds none of the anchors.
    static func scrollView(
        on root: UIView, without anchors: [UIView], thatMoves direction: ControllerFocusDirection
    ) -> UIScrollView? {
        let controller = viewController(of: root).flatMap(navigationController(around:))?.topViewController
        return descendants(of: controller?.view ?? root.superview ?? root)
            .compactMap { $0 as? UIScrollView }
            .filter { scrollView in
                scrollView.isScrollEnabled && canMove(scrollView, direction)
                    && !anchors.contains { $0.isDescendant(of: scrollView) }
            }
            .max { $0.bounds.width * $0.bounds.height < $1.bounds.width * $1.bounds.height }
    }

    static func step(
        _ scrollView: UIScrollView, _ direction: ControllerFocusDirection
    ) -> ControllerFocusStepScroll {
        let offset = stepOffset(scrollView, direction)
        scrollView.setContentOffset(offset, animated: true)
        return ControllerFocusStepScroll(scrollView: scrollView, offset: offset)
    }

    private static func canMove(_ scrollView: UIScrollView, _ direction: ControllerFocusDirection) -> Bool {
        let step = stepOffset(scrollView, direction)
        // A layout rounds its content to a fraction of a point.
        return abs(step.x - scrollView.contentOffset.x) >= 1 || abs(step.y - scrollView.contentOffset.y) >= 1
    }

    private static func stepOffset(
        _ scrollView: UIScrollView, _ direction: ControllerFocusDirection
    ) -> CGPoint {
        let visible = scrollView.bounds.inset(by: scrollView.adjustedContentInset)
        var offset = scrollView.contentOffset
        switch direction {
        case .up: offset.y -= visible.height * stepFraction
        case .down: offset.y += visible.height * stepFraction
        case .left: offset.x -= visible.width * stepFraction
        case .right: offset.x += visible.width * stepFraction
        }
        let end = clamped(offset, in: scrollView)
        // A move down must not pull back a scroll view that rests outside
        // its limits.
        switch direction {
        case .up, .down: return CGPoint(x: scrollView.contentOffset.x, y: end.y)
        case .left, .right: return CGPoint(x: end.x, y: scrollView.contentOffset.y)
        }
    }

    private static func descendants(of view: UIView) -> [UIView] {
        view.subviews.flatMap { [$0] + descendants(of: $0) }
    }

    /// The target shows inside the window and inside the visible part of
    /// each scroll view around it.
    static func isOnScreen(_ target: ControllerFocusTarget) -> Bool {
        guard let anchor = target.anchor, let window = anchor.window, let frame = target.frame else {
            return false
        }
        let visible = scrollViews(around: anchor).reduce(window.bounds) { visible, scrollView in
            visible.intersection(
                scrollView.convert(scrollView.bounds.inset(by: scrollView.adjustedContentInset), to: nil))
        }
        return frame.intersects(visible)
    }

    /// Pops the navigation stack around the target when its back button
    /// shows, which is when a touch user could go back too.
    static func popNavigation(around target: ControllerFocusTarget?, in window: UIWindow?) -> Bool {
        let controller = target?.anchor.flatMap(viewController(of:)) ?? topPresented(in: window)
        guard let navigation = controller.flatMap(navigationController(around:)),
            navigation.viewControllers.count > 1, !navigation.isNavigationBarHidden,
            navigation.topViewController?.navigationItem.hidesBackButton == false
        else { return false }
        navigation.popViewController(animated: true)
        return true
    }

    /// The page of the navigation stack that holds the view, or the
    /// view's window outside a stack. Nil while another page is on top.
    static func frontPage(of view: UIView) -> AnyObject? {
        for responder in sequence(first: view as UIResponder, next: \.next) {
            // The bar's buttons belong to the page in front.
            if let navigation = responder as? UINavigationController { return navigation.topViewController }
            guard let page = responder as? UIViewController, let navigation = page.navigationController,
                page.parent === navigation
            else { continue }
            return navigation.topViewController === page ? page : nil
        }
        return view.window
    }

    /// False while the top sheet turned off its swipe down.
    static func topPresentationCanDismiss(in window: UIWindow?) -> Bool {
        guard let presented = topPresented(in: window), presented !== window?.rootViewController else {
            return true
        }
        if presented.isModalInPresentation { return false }
        guard let presentation = presented.presentationController else { return true }
        return presentation.delegate?.presentationControllerShouldDismiss?(presentation) ?? true
    }

    /// The view is on the screen that shows in front of all others.
    static func isInFront(_ view: UIView?, in window: UIWindow) -> Bool {
        guard let view, view.window === window, let owner = viewController(of: view) else { return false }
        let screen = sequence(first: owner, next: \.parent).reduce(owner) { $1 }
        return screen === topPresented(in: window)
    }

    /// The system draws the share sheet, so B can only close it.
    static func dismissShareSheet(in window: UIWindow?) {
        guard let share = topPresented(in: window) as? UIActivityViewController else { return }
        share.presentingViewController?.dismiss(animated: true)
    }

    /// An active search field is a presented controller too, but the
    /// screen it searches stays in front.
    private static func topPresented(in window: UIWindow?) -> UIViewController? {
        var top = window?.rootViewController
        var last = top
        while let next = last?.presentedViewController, !next.isBeingDismissed {
            if !(next is UISearchController) { top = next }
            last = next
        }
        return top
    }

    private static func scrollViews(around view: UIView) -> [UIScrollView] {
        sequence(first: view.superview) { $0?.superview }
            .compactMap { $0 as? UIScrollView }
            .filter(\.isScrollEnabled)
    }

    private static func viewController(of view: UIView) -> UIViewController? {
        sequence(first: view.next) { $0?.next }.lazy.compactMap { $0 as? UIViewController }.first
    }

    /// A toolbar button sits in the navigation bar, whose responder is the
    /// navigation controller itself. A sheet's root may hold the stack as
    /// a child.
    private static func navigationController(around controller: UIViewController) -> UINavigationController? {
        if let navigation = controller as? UINavigationController { return navigation }
        if let navigation = controller.navigationController { return navigation }
        return controller.children.lazy.compactMap(navigationController(around:)).first
    }

    private static func offset(revealing rect: CGRect, in scrollView: UIScrollView) -> CGPoint {
        let visible = scrollView.bounds.inset(by: scrollView.adjustedContentInset)
        var offset = scrollView.contentOffset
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

    private static func clamped(_ offset: CGPoint, in scrollView: UIScrollView) -> CGPoint {
        let insets = scrollView.adjustedContentInset
        let size = scrollView.contentSize
        let bounds = scrollView.bounds.size
        let minX = -insets.left
        let minY = -insets.top
        let maxX = max(minX, size.width - bounds.width + insets.right)
        let maxY = max(minY, size.height - bounds.height + insets.bottom)
        return CGPoint(x: min(max(offset.x, minX), maxX), y: min(max(offset.y, minY), maxY))
    }
}
