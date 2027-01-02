// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Mateo M. Additional terms apply: see ADDITIONAL-TERMS.md.

import SwiftUI
import UIKit

struct ControllerFocusTargetID: Hashable {
    private let raw = UUID()
}

struct ControllerFocusScopeID: Hashable {
    private let raw = UUID()
}

enum ControllerFocusDirection {
    case up, down, left, right
}

enum ControllerCommand: Equatable {
    case move(ControllerFocusDirection)
    /// The A button.
    case activate
    /// The B button.
    case back
    /// The Y button.
    case more
}

/// One control a controller can focus. The view that registers it
/// writes its current actions here on each body pass, so the engine
/// always runs the actions of the latest body.
@MainActor
final class ControllerFocusTarget {
    let id = ControllerFocusTargetID()
    /// The target's frame comes from this view when a command needs it.
    /// Its superviews are the scroll views and the navigation controller
    /// around the target.
    weak var anchor: UIView?
    var activate: () -> Void = {}
    var more: (() -> Void)?

    /// In window coordinates. Nil while the anchor is out of a window or
    /// has no size.
    var frame: CGRect? {
        guard let anchor, anchor.window != nil, !anchor.bounds.isEmpty else { return nil }
        return anchor.convert(anchor.bounds, to: nil)
    }
}

/// A view that fills a scope. It tells which screen the scope is on.
@MainActor
final class ControllerFocusScopeRoot {
    weak var view: UIView?
}

/// The root content, a sheet, or a dialog. Only the top scope is
/// navigable.
@MainActor
private struct ControllerFocusScope {
    let id: ControllerFocusScopeID
    let root: ControllerFocusScopeRoot
    /// Presentation order. The highest is the top.
    let order: Int
    /// What B does when no navigation stack can pop.
    let dismiss: (() -> Void)?
    /// Where the focus was on each page of the scope's navigation stack,
    /// so going back finds the row that opened the page.
    let places = NSMapTable<AnyObject, ControllerFocusPlace>.weakToStrongObjects()
}

/// Where the focus was on one page. The frame finds the nearest target
/// when the focused one went away.
private final class ControllerFocusPlace {
    var id: ControllerFocusTargetID
    var frame: CGRect

    init(id: ControllerFocusTargetID, frame: CGRect) {
        self.id = id
        self.frame = frame
    }
}

/// Focus for people who use Empo with a controller alone. iOS has no
/// controller focus engine, so Empo keeps its own: the targets on
/// screen, the scopes, and the focused target. The focus ring shows
/// while `isActive`, from the first controller input to the next touch.
@MainActor
@Observable
final class ControllerFocus {
    static let shared = ControllerFocus()

    /// A target of the top scope, or nil.
    private(set) var focusedID: ControllerFocusTargetID?
    private(set) var isActive = false

    @ObservationIgnored weak var window: UIWindow?
    @ObservationIgnored private var targets: [ControllerFocusTargetID: Registration] = [:]
    @ObservationIgnored private var scopes: [ControllerFocusScopeID: ControllerFocusScope] = [:]
    @ObservationIgnored private var nextOrder = 0
    @ObservationIgnored private var pendingMove: PendingMove?

    private struct Registration {
        let target: ControllerFocusTarget
        let scope: ControllerFocusScopeID
    }

    /// A move that found nothing, waiting for the rows that its scroll
    /// brings in.
    private struct PendingMove {
        let direction: ControllerFocusDirection
        let scroll: ControllerFocusStepScroll
    }

    /// True while a sheet is open over the root. A game in front gives
    /// the controller to the sheet for that time.
    private(set) var hasScopeOverRoot = false

    private var topScope: ControllerFocusScope? { scopes.values.max { $0.order < $1.order } }

    // MARK: - Registration

    /// A new scope is the top one, so focus leaves the scope under it
    /// until the new scope's targets register.
    func openScope(
        _ id: ControllerFocusScopeID, root: ControllerFocusScopeRoot, dismiss: (() -> Void)?
    ) {
        guard scopes[id] == nil else { return }
        scopes[id] = ControllerFocusScope(id: id, root: root, order: nextOrder, dismiss: dismiss)
        nextOrder += 1
        hasScopeOverRoot = scopes.count > 1
        focusedID = nil
        pendingMove = nil
    }

    func closeScope(_ id: ControllerFocusScopeID) {
        guard scopes.removeValue(forKey: id) != nil else { return }
        pendingMove = nil
        hasScopeOverRoot = scopes.count > 1
        if focusedTarget == nil {
            focusedID = nil
            resolveFocus()
        }
    }

    func register(_ target: ControllerFocusTarget, in scope: ControllerFocusScopeID) {
        targets[target.id] = Registration(target: target, scope: scope)
    }

    func unregister(_ target: ControllerFocusTarget) {
        targets[target.id] = nil
    }

    // MARK: - Input

    /// The first input after a touch only shows the focus. B acts at once,
    /// because going back needs no focus.
    func handle(_ command: ControllerCommand) {
        pendingMove = nil
        guard !isCovered else {
            if command == .back { ControllerFocusUIKit.dismissShareSheet(in: window) }
            return
        }
        if command == .back {
            isActive = true
            back()
            return
        }
        guard isActive, let current = focusedTarget else {
            isActive = true
            resolveFocus()
            if let focusedTarget {
                ControllerFocusUIKit.reveal(focusedTarget)
            } else if case .move(let direction) = command {
                scrollText(direction)
            }
            return
        }
        switch command {
        case .move(let direction): move(direction, from: current)
        case .activate: current.activate()
        case .more: current.more?()
        case .back: break
        }
    }

    /// Runs once a frame while a controller is connected. A new sheet's
    /// targets register after the sheet appears, and lazy rows register
    /// only once a scroll brings them in, so focus resolves here.
    func tick() {
        guard isActive, !isCovered else { return }
        if let pendingMove, let current = focusedTarget {
            if moveFocus(pendingMove.direction, from: current) || pendingMove.scroll.isDone {
                self.pendingMove = nil
            }
        }
        if let current = focusedTarget {
            remember(current)
        } else {
            resolveFocus()
        }
    }

    func deactivate() {
        isActive = false
        pendingMove = nil
    }

    /// True while a screen that is not the top scope is in front: an
    /// alert, a share sheet, or a sheet on its way in or out. The
    /// controller must not act on what is under it.
    private var isCovered: Bool {
        guard let window, let topScope else { return false }
        return !ControllerFocusUIKit.isInFront(topScope.root.view, in: window)
    }

    // MARK: - Focus

    private var focusedTarget: ControllerFocusTarget? {
        guard let focusedID, let registration = targets[focusedID],
            registration.scope == topScope?.id, registration.target.frame != nil,
            page(of: registration.target) != nil
        else { return nil }
        return registration.target
    }

    /// The targets of the top scope that a move can reach. The page under
    /// a pushed one keeps its targets until the push ends.
    private var reachable: [(target: ControllerFocusTarget, frame: CGRect)] {
        guard let top = topScope?.id else { return [] }
        return targets.values.compactMap { registration in
            guard registration.scope == top, page(of: registration.target) != nil else { return nil }
            return registration.target.frame.map { (registration.target, $0) }
        }
    }

    private func page(of target: ControllerFocusTarget) -> AnyObject? {
        target.anchor.flatMap(ControllerFocusUIKit.frontPage(of:))
    }

    private func focus(_ target: ControllerFocusTarget) {
        focusedID = target.id
        remember(target)
        if isActive { ControllerFocusUIKit.reveal(target) }
    }

    private func remember(_ target: ControllerFocusTarget) {
        guard let frame = target.frame, let page = page(of: target), let places = topScope?.places else {
            return
        }
        if let place = places.object(forKey: page) {
            place.id = target.id
            place.frame = frame
        } else {
            places.setObject(ControllerFocusPlace(id: target.id, frame: frame), forKey: page)
        }
    }

    private func move(_ direction: ControllerFocusDirection, from current: ControllerFocusTarget) {
        guard !moveFocus(direction, from: current) else { return }
        guard let scrollView = ControllerFocusUIKit.scrollView(around: current, thatMoves: direction) else {
            scrollText(direction)
            return
        }
        let scroll = ControllerFocusUIKit.step(scrollView, direction)
        pendingMove = PendingMove(direction: direction, scroll: scroll)
    }

    /// Text that no target sits in, such as a license or a long note over
    /// pinned buttons, scrolls when a move has nowhere to go.
    private func scrollText(_ direction: ControllerFocusDirection) {
        guard let root = topScope?.root.view else { return }
        let anchors = reachable.compactMap(\.target.anchor)
        guard
            let text = ControllerFocusUIKit.scrollView(on: root, without: anchors, thatMoves: direction)
        else { return }
        _ = ControllerFocusUIKit.step(text, direction)
    }

    /// The focus leaves a scroll view only once it is at its end, so a
    /// move past the last row on screen brings in the next rows and does
    /// not jump to a pinned button.
    private func moveFocus(_ direction: ControllerFocusDirection, from current: ControllerFocusTarget) -> Bool
    {
        guard let origin = current.frame else { return false }
        let scrollView = ControllerFocusUIKit.scrollView(around: current, thatMoves: direction)
        let candidates = reachable.filter { candidate in
            candidate.target !== current
                && scrollView.map { candidate.target.anchor?.isDescendant(of: $0) == true } ?? true
        }
        let next = Self.nextTarget(
            from: origin, direction: direction, candidates: candidates.map { ($0.target.id, $0.frame) })
        guard let next, let target = targets[next]?.target else { return false }
        focus(target)
        return true
    }

    /// The first focus of a page: the target it last had, else the
    /// nearest to where that was, else the top-leading one on screen.
    private func resolveFocus() {
        guard focusedTarget == nil, let places = topScope?.places else { return }
        let candidates = reachable
        let place = candidates.lazy
            .compactMap { self.page(of: $0.target) }
            .compactMap { places.object(forKey: $0) }
            .first
        if let place {
            let last = candidates.first { $0.target.id == place.id }
            let nearest = candidates.min {
                $0.frame.distance(to: place.frame) < $1.frame.distance(to: place.frame)
            }
            if let target = (last ?? nearest)?.target { focus(target) }
            return
        }
        let visible = candidates.filter { ControllerFocusUIKit.isOnScreen($0.target) }
        let pool = visible.isEmpty ? candidates : visible
        if let first = pool.min(by: { Self.readsBefore($0.frame, $1.frame) }) { focus(first.target) }
    }

    // MARK: - Back

    /// B does what the visible back button does, else closes the top
    /// scope the way a swipe down would.
    private func back() {
        if ControllerFocusUIKit.popNavigation(around: focusedTarget, in: window) { return }
        guard let dismiss = topScope?.dismiss, ControllerFocusUIKit.topPresentationCanDismiss(in: window)
        else { return }
        dismiss()
    }

    // MARK: - Geometry

    /// The target a move in `direction` reaches from `origin`. A candidate
    /// must start past the middle of the origin and end past its far edge,
    /// so a move never lands on a neighbor in the same row or on a card
    /// around the origin. Among those, the one with the least distance
    /// along the move wins, with three times the gap across the move
    /// added, so a target in line beats a nearer one off to the side.
    static func nextTarget(
        from origin: CGRect,
        direction: ControllerFocusDirection,
        candidates: [(id: ControllerFocusTargetID, frame: CGRect)]
    ) -> ControllerFocusTargetID? {
        let from = AxisRect(origin, direction)
        return candidates.compactMap {
            candidate -> (id: ControllerFocusTargetID, score: CGFloat, frame: CGRect)? in
            let to = AxisRect(candidate.frame, direction)
            guard to.alongMin >= from.alongMid, to.alongMax > from.alongMax else { return nil }
            let along = max(0, to.alongMin - from.alongMax)
            let across = max(0, max(from.crossMin, to.crossMin) - min(from.crossMax, to.crossMax))
            let offset = abs(from.crossMid - to.crossMid)
            return (candidate.id, along + 3 * across + offset / 20, candidate.frame)
        }
        .min { $0.score != $1.score ? $0.score < $1.score : readsBefore($0.frame, $1.frame) }?
        .id
    }

    /// Reading order: rows top to bottom, each row leading to trailing.
    private static func readsBefore(_ a: CGRect, _ b: CGRect) -> Bool {
        let rowTolerance: CGFloat = 8
        if abs(a.minY - b.minY) > rowTolerance { return a.minY < b.minY }
        return UIApplication.shared.userInterfaceLayoutDirection == .rightToLeft
            ? a.maxX > b.maxX : a.minX < b.minX
    }
}

/// A rect seen along a move: `along` grows in the direction of the
/// move, `cross` runs across it.
private struct AxisRect {
    let alongMin: CGFloat
    let alongMax: CGFloat
    let crossMin: CGFloat
    let crossMax: CGFloat

    var alongMid: CGFloat { (alongMin + alongMax) / 2 }
    var crossMid: CGFloat { (crossMin + crossMax) / 2 }

    init(_ rect: CGRect, _ direction: ControllerFocusDirection) {
        switch direction {
        case .down: (alongMin, alongMax, crossMin, crossMax) = (rect.minY, rect.maxY, rect.minX, rect.maxX)
        case .up: (alongMin, alongMax, crossMin, crossMax) = (-rect.maxY, -rect.minY, rect.minX, rect.maxX)
        case .right: (alongMin, alongMax, crossMin, crossMax) = (rect.minX, rect.maxX, rect.minY, rect.maxY)
        case .left: (alongMin, alongMax, crossMin, crossMax) = (-rect.maxX, -rect.minX, rect.minY, rect.maxY)
        }
    }
}

extension CGRect {
    fileprivate func distance(to other: CGRect) -> CGFloat {
        hypot(midX - other.midX, midY - other.midY)
    }
}
