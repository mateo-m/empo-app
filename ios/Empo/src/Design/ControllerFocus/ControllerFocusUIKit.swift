// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Mateo M. Additional terms apply: see ADDITIONAL-TERMS.md.

import SwiftUI
import UIKit

typealias PlatformApplication = UIApplication
typealias PlatformView = UIView
typealias PlatformWindow = UIWindow

/// The view that places a target or a scope on screen.
struct ControllerFocusAnchor: UIViewRepresentable {
    let attach: (UIView) -> Void

    func makeUIView(context: Context) -> UIView {
        let view = AnchorView()
        view.attach = attach
        view.isUserInteractionEnabled = false
        view.isAccessibilityElement = false
        return view
    }

    func updateUIView(_ view: UIView, context: Context) {}
}

private final class AnchorView: UIView {
    var attach: ((UIView) -> Void)?

    /// SwiftUI can replace the view of a row, and still updates the old one
    /// after it makes the new one. Only the new one comes into the window.
    override func didMoveToWindow() {
        if window != nil { attach?(self) }
    }
}

/// An animated scroll of the engine, and where it ends.
struct ControllerFocusScroll {
    weak var scrollView: UIScrollView?
    let offset: CGPoint

    @MainActor var remaining: CGPoint {
        guard let origin = scrollView?.contentOffset else { return .zero }
        return CGPoint(x: offset.x - origin.x, y: offset.y - origin.y)
    }

    @MainActor var isDone: Bool {
        guard let scrollView else { return true }
        if abs(scrollView.contentOffset.x - offset.x) < 0.5,
            abs(scrollView.contentOffset.y - offset.y) < 0.5
        {
            return true
        }
        // Rows that come or go stop the scroll on its way.
        if #available(iOS 17.4, *) { return !scrollView.isScrollAnimating }
        let end = ControllerFocusPlatform.clamped(offset, in: scrollView)
        return abs(scrollView.contentOffset.x - end.x) < 0.5
            && abs(scrollView.contentOffset.y - end.y) < 0.5
    }
}

struct ControllerFocusBarButtons {
    let bar: UINavigationBar
    /// The page's own Back or Cancel button.
    let leading: UIBarButtonItem?
    let all: [UIBarButtonItem]
}

/// The UIKit side of controller focus. SwiftUI's scroll views, lists
/// and navigation stacks are UIKit views and controllers, and a target's
/// anchor view sits inside them.
@MainActor
enum ControllerFocusPlatform {
    static var reducesMotion: Bool { UIAccessibility.isReduceMotionEnabled }

    static func drawsRingOverPage(_ target: ControllerFocusTarget) -> Bool { true }

    /// The room kept between a revealed target and the edge of its
    /// scroll view, past the focus ring.
    private static let revealMargin = Spacing.xl + ControllerFocusRing.outset

    /// How much of the visible height one scroll step moves, so the rows
    /// that were at the edge stay in view.
    private static let stepFraction: CGFloat = 0.6

    static func frame(of rect: CGRect, in view: UIView, of window: UIWindow) -> CGRect {
        view.convert(rect, to: window)
    }

    /// Returns the scrolls it started.
    static func reveal(_ target: ControllerFocusTarget) -> [ControllerFocusScroll] {
        guard let anchor = target.anchor, anchor.window != nil else { return [] }
        var scrolls: [ControllerFocusScroll] = []
        let ringed = listRow(around: anchor)?.frame ?? anchor.bounds
        // An inner scroll moves the target in every outer scroll view.
        var shift = CGPoint.zero
        for scrollView in scrollViews(around: anchor) {
            let rect = anchor.convert(ringed, to: scrollView)
                .offsetBy(dx: -shift.x, dy: -shift.y)
                .insetBy(dx: -revealMargin, dy: -revealMargin)
            let offset = clamped(offset(revealing: rect, in: scrollView), in: scrollView)
            guard offset != scrollView.contentOffset else { continue }
            shift.x += offset.x - scrollView.contentOffset.x
            shift.y += offset.y - scrollView.contentOffset.y
            scrollView.setContentOffset(offset, animated: true)
            scrolls.append(ControllerFocusScroll(scrollView: scrollView, offset: offset))
        }
        return scrolls
    }

    /// Presses the list row around the view. SwiftUI opens a row's
    /// navigation link from the list's selection callback and gives the
    /// link no action that a style or a gesture could run.
    static func selectRow(around view: UIView) {
        guard let (_, list, row) = listCell(around: view),
            list.delegate?.collectionView?(list, shouldSelectItemAt: row) != false
        else { return }
        list.selectItem(at: row, animated: false, scrollPosition: [])
        list.delegate?.collectionView?(list, didSelectItemAt: row)
    }

    /// The ring of the only control of a list row, in the space of the
    /// control. It goes around the row and not around the control's text,
    /// and is round only where the list rounds the row. Nil for a control
    /// with no margin in its row, such as a card.
    static func listRow(around view: UIView) -> ControllerFocusOutline? {
        guard let (cell, _, _) = listCell(around: view),
            ControllerFocus.shared.isOnlyTarget(view, in: cell.bounds, of: cell)
        else { return nil }
        let row = cell.convert(cell.bounds, to: view)
        guard row.minX < view.bounds.minX, row.maxX > view.bounds.maxX else { return nil }
        func radius(_ corner: UIRectCorner, _ mask: CACornerMask) -> CGFloat {
            if #available(iOS 26, *) { return cell.effectiveRadius(corner: corner) }
            return cell.layer.maskedCorners.contains(mask) ? cell.layer.cornerRadius : 0
        }
        return ControllerFocusOutline(
            frame: row,
            radii: RectangleCornerRadii(
                topLeading: radius(.topLeft, .layerMinXMinYCorner),
                bottomLeading: radius(.bottomLeft, .layerMinXMaxYCorner),
                bottomTrailing: radius(.bottomRight, .layerMaxXMaxYCorner),
                topTrailing: radius(.topRight, .layerMaxXMinYCorner)))
    }

    /// Nil in a header or a footer, which are cells with no index path.
    private static func listCell(
        around view: UIView
    ) -> (cell: UICollectionViewCell, list: UICollectionView, row: IndexPath)? {
        let ancestors = sequence(first: view, next: \.superview)
        guard let cell = ancestors.lazy.compactMap({ $0 as? UICollectionViewCell }).first,
            let list = ancestors.lazy.compactMap({ $0 as? UICollectionView }).first,
            let row = list.indexPath(for: cell)
        else { return nil }
        return (cell, list, row)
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
        let controller = viewController(of: root)
        let page = controller.flatMap(navigationController(around:))?.topViewController ?? controller
        return descendants(of: page?.view ?? root)
            .compactMap { $0 as? UIScrollView }
            .filter { scrollView in
                scrollView.isScrollEnabled && canMove(scrollView, direction)
                    && !anchors.contains { $0.isDescendant(of: scrollView) }
            }
            .max { $0.bounds.width * $0.bounds.height < $1.bounds.width * $1.bounds.height }
    }

    static func step(
        _ scrollView: UIScrollView, _ direction: ControllerFocusDirection
    ) -> ControllerFocusScroll {
        let offset = stepOffset(scrollView, direction)
        scrollView.setContentOffset(offset, animated: true)
        return ControllerFocusScroll(scrollView: scrollView, offset: offset)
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
        // A scroll view can rest outside its limits, and a move must not
        // pull it back.
        return switch direction {
        case .up: CGPoint(x: scrollView.contentOffset.x, y: min(end.y, scrollView.contentOffset.y))
        case .down: CGPoint(x: scrollView.contentOffset.x, y: max(end.y, scrollView.contentOffset.y))
        case .left: CGPoint(x: min(end.x, scrollView.contentOffset.x), y: scrollView.contentOffset.y)
        case .right: CGPoint(x: max(end.x, scrollView.contentOffset.x), y: scrollView.contentOffset.y)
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
            var covered = scrollView.adjustedContentInset
            // Rows show through under the home indicator.
            covered.bottom = max(0, covered.bottom - window.safeAreaInsets.bottom)
            return visible.intersection(scrollView.convert(scrollView.bounds.inset(by: covered), to: nil))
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
        var page: UIViewController?
        for responder in sequence(first: view as UIResponder, next: \.next) {
            guard let controller = responder as? UIViewController else { continue }
            guard let navigation = controller as? UINavigationController else {
                page = controller
                continue
            }
            // The bar's buttons belong to the page in front.
            guard let page, !view.isDescendant(of: navigation.navigationBar) else {
                return navigation.topViewController
            }
            // A page on its way out still has the stack as its next
            // responder, but the stack no longer holds it.
            return page === navigation.topViewController ? page : nil
        }
        return view.window
    }

    /// The buttons of the front page's bar that UIKit draws. SwiftUI turns
    /// a plain toolbar button into an item with no view, so the anchor in
    /// it never reaches a window. An item with a view has that anchor.
    static func barButtons(in window: UIWindow?) -> ControllerFocusBarButtons? {
        guard let navigation = topPresented(in: window).flatMap(navigationController(around:)),
            !navigation.isNavigationBarHidden, let page = navigation.topViewController?.navigationItem
        else { return nil }
        let leading = pressable(page.leadingItemGroups, or: page.leftBarButtonItems)
        let trailing = pressable(page.trailingItemGroups, or: page.rightBarButtonItems)
        return ControllerFocusBarButtons(
            bar: navigation.navigationBar, leading: leading.first(where: \.isEnabled),
            all: leading + pressable(page.centerItemGroups) + trailing)
    }

    /// SwiftUI hosts a toolbar button that has a style in the bar. Such a
    /// button registers like the content does.
    static func isInToolbar(_ view: UIView) -> Bool {
        navigationBar(around: view) != nil
    }

    static func navigationBar(around view: UIView) -> UINavigationBar? {
        sequence(first: view, next: \.superview).lazy.compactMap { $0 as? UINavigationBar }.first
    }

    /// The groups replace the items on the same side of the bar, and do not
    /// list them.
    private static func pressable(
        _ groups: [UIBarButtonItemGroup], or items: [UIBarButtonItem]? = nil
    ) -> [UIBarButtonItem] {
        (groups.isEmpty ? items ?? [] : groups.flatMap(\.barButtonItems))
            .filter { $0.customView == nil && $0.action != nil && !$0.isHidden }
    }

    static func press(_ button: UIBarButtonItem) {
        guard let action = button.action else { return }
        UIApplication.shared.sendAction(action, to: button.target, from: button, for: nil)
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
        guard let view, view.window === window, let screen = screen(of: view) else { return false }
        // A permission prompt of iOS makes the app inactive.
        guard window.windowScene?.activationState != .foregroundInactive else { return false }
        return screen === topPresented(in: window)
    }

    static func closeSheet(over view: UIView) {
        guard let screen = screen(of: view), let sheet = screen.presentedViewController,
            !sheet.isBeingDismissed, !(sheet is UISearchController)
        else { return }
        screen.dismiss(animated: true)
    }

    private static func screen(of view: UIView) -> UIViewController? {
        viewController(of: view).map { owner in
            sequence(first: owner, next: \.parent).reduce(owner) { $1 }
        }
    }

    /// A second press of A must not answer a sheet that is still opening.
    static func isOpening(in window: UIWindow?) -> Bool {
        topPresented(in: window)?.isBeingPresented ?? false
    }

    /// The system draws the share sheet and the screens that open from it,
    /// so B can only close them.
    static func closeSystemScreen(in window: UIWindow?) -> Bool {
        guard let top = topPresented(in: window),
            let share = sequence(first: top, next: \.presentingViewController)
                .first(where: { $0 is UIActivityViewController })
        else { return false }
        share.presentingViewController?.dismiss(animated: true)
        return true
    }

    /// Where the iOS keyboard types.
    static func editedFieldFrame(in window: UIWindow?) -> CGRect? {
        guard let window else { return nil }
        var views: [UIView] = [window]
        while let view = views.popLast() {
            if view.isFirstResponder, view is UITextInput {
                return frame(of: view.bounds, in: view, of: window)
            }
            views += view.subviews
        }
        return nil
    }

    /// A touch can have left the iOS keyboard open.
    static func closeSystemKeyboard() {
        UIApplication.shared.sendAction(
            #selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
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

    /// The innermost first.
    static func scrollViews(around view: UIView) -> [UIScrollView] {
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

    fileprivate static func clamped(_ offset: CGPoint, in scrollView: UIScrollView) -> CGPoint {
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
