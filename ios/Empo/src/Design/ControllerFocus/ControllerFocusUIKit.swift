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

    /// Scrolls the nearest scroll view around the target that can move
    /// in `direction` by one step. Nil when none can.
    static func stepScroll(
        around target: ControllerFocusTarget, _ direction: ControllerFocusDirection
    ) -> ControllerFocusStepScroll? {
        guard let anchor = target.anchor else { return nil }
        for scrollView in scrollViews(around: anchor) {
            let visible = scrollView.bounds.inset(by: scrollView.adjustedContentInset)
            var offset = scrollView.contentOffset
            switch direction {
            case .up: offset.y -= visible.height * stepFraction
            case .down: offset.y += visible.height * stepFraction
            case .left: offset.x -= visible.width * stepFraction
            case .right: offset.x += visible.width * stepFraction
            }
            offset = clamped(offset, in: scrollView)
            guard offset != scrollView.contentOffset else { continue }
            scrollView.setContentOffset(offset, animated: true)
            return ControllerFocusStepScroll(scrollView: scrollView, offset: offset)
        }
        return nil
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

    /// False while the top sheet turned off its swipe down.
    static func topPresentationCanDismiss(in window: UIWindow?) -> Bool {
        guard let presented = topPresented(in: window), presented !== window?.rootViewController else {
            return true
        }
        if presented.isModalInPresentation { return false }
        guard let presentation = presented.presentationController else { return true }
        return presentation.delegate?.presentationControllerShouldDismiss?(presentation) ?? true
    }

    /// A system alert is up. Alerts are not scopes yet, so the controller
    /// must not act on the screen under one.
    static func showsAlert(in window: UIWindow?) -> Bool {
        topPresented(in: window) is UIAlertController
    }

    private static func topPresented(in window: UIWindow?) -> UIViewController? {
        var top = window?.rootViewController
        while let next = top?.presentedViewController, !next.isBeingDismissed {
            top = next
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
