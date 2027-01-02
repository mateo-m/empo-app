// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Mateo M. Additional terms apply: see ADDITIONAL-TERMS.md.

import SwiftUI

struct ControllerFocusTargetID: Hashable {
    private let raw = UUID()
}

struct ControllerFocusScopeID: Hashable {
    private let raw = UUID()
}

enum ControllerFocusDirection {
    case up, down, left, right

    fileprivate var isSideways: Bool { self == .left || self == .right }
}

/// Which target of a page takes its first focus. Reading order decides
/// between equals.
enum ControllerFocusPriority {
    /// The selected option of a list.
    case first
    case normal
    /// A close button, which comes before the content in reading order.
    case last
    /// A destructive answer. It never takes the first focus while the page
    /// has another target, even one that is scrolled out of view.
    case destructive
}

enum ControllerCommand: Equatable {
    case move(ControllerFocusDirection)
    /// The A button.
    case activate
    /// The B button.
    case back
    /// The Y button.
    case more
    /// A button that types on the controller keyboard. Elsewhere, it runs
    /// a shortcut of the screen.
    case type(ControllerKeyboardShortcut)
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
    weak var anchor: PlatformView?
    #if os(iOS)
    /// Set on a button that UIKit draws in a navigation bar. The bar is
    /// the anchor, and the item knows the button's frame.
    weak var barButton: UIBarButtonItem?
    #endif
    var activate: () -> Void = {}
    var more: (() -> Void)?
    /// What right (1) and left (-1) do on a control that holds a value,
    /// in place of a move.
    var adjust: ((Int) -> Void)?
    var assignedPriority = ControllerFocusPriority.normal
    /// The Back icon of a sheet that is past its first step. B presses it.
    var isBack = false

    var priority: ControllerFocusPriority {
        #if os(macOS)
        if assignedPriority == .normal, let anchor, ControllerFocusPlatform.isInToolbar(anchor) {
            return .last
        }
        #endif
        return assignedPriority
    }

    /// In coordinates that all targets of a scope share, with y down. Nil
    /// while the anchor is out of a window or has no size.
    var frame: CGRect? {
        guard let anchor, let window = anchor.window else { return nil }
        #if os(iOS)
        if let barButton { return barButton.frame(in: window) }
        #endif
        guard !anchor.bounds.isEmpty else { return nil }
        return ControllerFocusPlatform.frame(of: anchor, in: window)
    }
}

/// What the Menu and shoulder buttons do on a screen.
struct ControllerFocusShortcuts {
    var menu: (() -> Void)?
    var previous: (() -> Void)?
    var next: (() -> Void)?

    fileprivate func action(of button: ControllerKeyboardShortcut) -> (() -> Void)? {
        switch button {
        case .done: menu
        case .caretLeft: previous
        case .caretRight: next
        case .shift, .symbols, .delete, .space: nil
        }
    }
}

/// A view that fills a scope. It tells which screen the scope is on.
@MainActor
final class ControllerFocusScopeRoot {
    weak var view: PlatformView?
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

/// Focus for people who use Empo with a controller alone. iOS and macOS
/// have no controller focus engine, so Empo keeps its own: the targets on
/// screen, the scopes, and the focused target. The focus ring shows
/// while `isActive`, from the first controller input to the next touch,
/// click or key.
@MainActor
@Observable
final class ControllerFocus {
    static let shared = ControllerFocus()

    /// A target of the top scope, or nil.
    private(set) var focusedID: ControllerFocusTargetID?
    private(set) var isActive = false
    /// The SF Symbols of the buttons on the controller that pressed last.
    /// Y is a triangle on a PlayStation controller.
    var symbolNames: [PadButton: String] = [:]
    /// True while a game has the controller that the user plays with.
    @ObservationIgnored private var isYielded = false
    /// How many things hold the focus still. A web sign-in does, because
    /// its prompt and page take only touches and iOS still reports the app
    /// as active under them. So does the setup of a controller, which
    /// reads each press itself.
    @ObservationIgnored var pauses = 0

    /// The window that takes the input. On the Mac, this is the key window.
    @ObservationIgnored weak var window: PlatformWindow?
    @ObservationIgnored private var targets: [ControllerFocusTargetID: Registration] = [:]
    @ObservationIgnored private var scopes: [ControllerFocusScopeID: ControllerFocusScope] = [:]
    /// What the keyboard buttons do in each scope that shows the controller
    /// keyboard. The content of a sheet appears before its scope opens.
    @ObservationIgnored private var keyboards:
        [ControllerFocusScopeID: (ControllerKeyboardShortcut) -> Void] = [:]
    @ObservationIgnored private var shortcuts: [ControllerFocusScopeID: ControllerFocusShortcuts] = [:]
    @ObservationIgnored private var nextOrder = 0
    @ObservationIgnored private var pendingMove: PendingMove?
    /// The scrolls that bring the focused target into view.
    @ObservationIgnored private var revealScrolls: [ControllerFocusScroll] = []
    /// True while only a close button could take the focus of a page. The
    /// bar shows before the content, which takes the focus when it comes.
    @ObservationIgnored private var isFocusProvisional = false
    /// The targets of a sheet step that the user went back from, until the
    /// step before it is in place again.
    @ObservationIgnored private var leavingStep: Set<ControllerFocusTargetID> = []
    #if os(iOS)
    @ObservationIgnored private var barButtons: [ControllerFocusTarget] = []
    @ObservationIgnored private let barRing = ControllerFocusBarRing()
    #endif

    private struct Registration {
        let target: ControllerFocusTarget
        let scope: ControllerFocusScopeID
    }

    /// A move that found nothing, waiting for the rows that its scroll
    /// brings in.
    private struct PendingMove {
        let direction: ControllerFocusDirection
        let scroll: ControllerFocusScroll
    }

    /// True while a sheet is open over the root. A game in front gives
    /// the controller to the sheet for that time.
    private(set) var hasScopeOverRoot = false

    private var topScope: ControllerFocusScope? {
        #if os(macOS)
        // Each sheet is a window of its own, and other windows can be open.
        let scopes = scopes.values.filter { $0.root.view?.window === window }
        #else
        let scopes = scopes.values
        #endif
        return scopes.max { $0.order < $1.order }
    }

    private var keyboard: ((ControllerKeyboardShortcut) -> Void)? {
        topScope.flatMap { keyboards[$0.id] }
    }

    var showsKeyboard: Bool { keyboard != nil }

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
        leavingStep = []
        pendingMove = nil
    }

    func closeScope(_ id: ControllerFocusScopeID) {
        keyboards[id] = nil
        shortcuts[id] = nil
        guard scopes.removeValue(forKey: id) != nil else { return }
        leavingStep = []
        pendingMove = nil
        hasScopeOverRoot = scopes.count > 1
        if focusedTarget == nil {
            focusedID = nil
            resolveFocus()
        }
    }

    func setKeyboard(
        _ keyboard: @escaping (ControllerKeyboardShortcut) -> Void, in scope: ControllerFocusScopeID
    ) {
        keyboards[scope] = keyboard
    }

    func setShortcuts(_ shortcuts: ControllerFocusShortcuts, in scope: ControllerFocusScopeID) {
        self.shortcuts[scope] = shortcuts
    }

    func symbolName(of button: PadButton) -> String {
        symbolNames[button] ?? button.symbolName
    }

    /// Closes the sheet that covers the screen of `scope`.
    func closeSheet(over scope: ControllerFocusScopeID?) {
        guard let scope, let root = scopes[scope]?.root.view else { return }
        ControllerFocusPlatform.closeSheet(over: root)
    }

    func register(_ target: ControllerFocusTarget, in scope: ControllerFocusScopeID) {
        targets[target.id] = Registration(target: target, scope: scope)
    }

    func unregister(_ target: ControllerFocusTarget) {
        targets[target.id] = nil
    }

    #if os(iOS)
    private func registerBarButtons() {
        guard let scope = topScope?.id else { return }
        let front = ControllerFocusPlatform.barButtons(in: window)
        let items = front?.all ?? []
        barButtons.removeAll { target in
            guard !items.contains(where: { $0 === target.barButton }) else { return false }
            unregister(target)
            return true
        }
        for item in items where !barButtons.contains(where: { $0.barButton === item }) {
            let target = ControllerFocusTarget()
            target.anchor = front?.bar
            target.barButton = item
            target.assignedPriority = .last
            target.activate = { [weak item] in item.map(ControllerFocusPlatform.press) }
            barButtons.append(target)
        }
        for target in barButtons { register(target, in: scope) }
    }
    #endif

    private func updateBarRing(around target: ControllerFocusTarget?) {
        #if os(iOS)
        barRing.update(around: target)
        #endif
    }

    // MARK: - Input

    /// The first input after a touch only shows the focus. B acts at once,
    /// because going back needs no focus.
    func handle(_ command: ControllerCommand) {
        pendingMove = nil
        guard !isCovered else {
            #if os(iOS)
            if command == .back { ControllerFocusPlatform.dismissShareSheet(in: window) }
            #endif
            return
        }
        #if os(iOS)
        registerBarButtons()
        #endif
        defer { updateBarRing(around: focusedTarget) }
        if command == .back {
            isActive = true
            back()
            return
        }
        if let keyboard, let shortcut = command.shortcut {
            isActive = true
            if !ControllerFocusPlatform.isOpening(in: window) { keyboard(shortcut) }
            return
        }
        if case .type(let button) = command, isActive || button == .done, let topScope,
            let run = shortcuts[topScope.id]?.action(of: button)
        {
            isActive = true
            run()
            return
        }
        guard isActive, let current = focusedTarget else {
            isActive = true
            resolveFocus()
            if let focusedTarget {
                revealScrolls = ControllerFocusPlatform.reveal(focusedTarget)
            } else if case .move(let direction) = command {
                scrollText(direction)
            }
            return
        }
        isFocusProvisional = false
        switch command {
        case .move(.left) where current.adjust != nil: current.adjust?(-1)
        case .move(.right) where current.adjust != nil: current.adjust?(1)
        case .move(let direction): move(direction, from: current)
        case .activate where ControllerFocusPlatform.isOpening(in: window): break
        case .activate where current.isBack: pressBack(current)
        case .activate: current.activate()
        case .more: current.more?()
        case .back, .type: break
        }
    }

    /// Runs once a frame while a controller is connected. A new sheet's
    /// targets register after the sheet appears, and lazy rows register
    /// only once a scroll brings them in, so focus resolves here.
    func tick() {
        if isYielded {
            isYielded = false
            isActive = true
        }
        guard isActive, !isCovered else { return }
        #if os(iOS)
        registerBarButtons()
        #endif
        if let pendingMove, let current = focusedTarget {
            if moveFocus(pendingMove.direction, from: current) || pendingMove.scroll.isDone {
                self.pendingMove = nil
            }
        }
        if let current = focusedTarget, !isFocusProvisional {
            // A title that shrinks as the page scrolls moves the end of the
            // page, so the target can still be cut off at the end.
            if !revealScrolls.isEmpty, revealScrolls.allSatisfy(\.isDone) {
                revealScrolls = []
                _ = ControllerFocusPlatform.reveal(current)
            }
            remember(current)
        } else {
            resolveFocus()
        }
        updateBarRing(around: focusedTarget)
    }

    /// Hides the ring while a game has the controller. The next tick shows
    /// it again, unless a touch comes first.
    func yieldToGame(afterPress: Bool) {
        guard isActive || afterPress else { return }
        deactivate()
        isYielded = true
    }

    /// For a sheet that a button of the controller opens, so the first
    /// press in the sheet already acts.
    func activate() {
        isActive = true
    }

    func deactivate() {
        isActive = false
        isYielded = false
        pendingMove = nil
        updateBarRing(around: nil)
    }

    /// True while a screen that is not the top scope is in front: a
    /// system alert, a share sheet, or a sheet on its way in or out. The
    /// controller must not act on what is under it.
    private var isCovered: Bool {
        guard pauses == 0 else { return true }
        guard let window, let topScope else { return false }
        return !ControllerFocusPlatform.isInFront(topScope.root.view, in: window)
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
        target.anchor.flatMap(ControllerFocusPlatform.frontPage(of:))
    }

    private func focus(_ target: ControllerFocusTarget) {
        focusedID = target.id
        remember(target)
        if isActive { revealScrolls = ControllerFocusPlatform.reveal(target) }
    }

    /// The later steps of a sheet share its page, and only the first one
    /// keeps its place. Without this, the focus could land on the answer
    /// that now sits where the row was.
    private func remember(_ target: ControllerFocusTarget) {
        guard backIcon == nil, let frame = target.frame, let page = page(of: target),
            let places = topScope?.places
        else {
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
        guard let scrollView = ControllerFocusPlatform.scrollView(around: current, thatMoves: direction)
        else {
            scrollText(direction)
            return
        }
        let scroll = ControllerFocusPlatform.step(scrollView, direction)
        pendingMove = PendingMove(direction: direction, scroll: scroll)
    }

    /// Text that no target sits in, such as a license or a long note over
    /// pinned buttons, scrolls when a move has nowhere to go.
    private func scrollText(_ direction: ControllerFocusDirection) {
        guard let root = topScope?.root.view else { return }
        let anchors = reachable.compactMap(\.target.anchor)
        guard
            let text = ControllerFocusPlatform.scrollView(on: root, without: anchors, thatMoves: direction)
        else { return }
        _ = ControllerFocusPlatform.step(text, direction)
    }

    /// The focus leaves a scroll view only once it is at its end, so a
    /// move past the last row on screen brings in the next rows and does
    /// not jump to a pinned button.
    private func moveFocus(_ direction: ControllerFocusDirection, from current: ControllerFocusTarget) -> Bool
    {
        guard let origin = current.frame else { return false }
        let scrollView = ControllerFocusPlatform.scrollView(around: current, thatMoves: direction)
        let candidates = reachable.filter { candidate in
            candidate.target !== current
                && scrollView.map { candidate.target.anchor?.isDescendant(of: $0) == true } ?? true
                && !isInOtherRow(candidate, current: current, origin: origin, direction: direction)
        }
        let frames = candidates.map { (id: $0.target.id, frame: $0.frame) }
        let next =
            Self.nestedTarget(from: origin, direction: direction, candidates: frames)
            ?? Self.nextTarget(from: origin, direction: direction, candidates: frames)
            ?? (keyboard == nil
                ? nil : Self.wrappedTarget(from: origin, direction: direction, candidates: frames))
        guard let next, let target = targets[next]?.target else { return false }
        let list = list(of: current)
        let rows = candidates.filter { list != nil && self.list(of: $0.target) === list }
            .map { (id: $0.target.id, frame: $0.frame) }
        let skipped = target.frame.flatMap {
            Self.rowTarget(from: origin, to: $0, direction: direction, candidates: rows)
        }
        focus(skipped.flatMap { targets[$0]?.target } ?? target)
        return true
    }

    private func list(of target: ControllerFocusTarget) -> PlatformView? {
        target.anchor.flatMap { ControllerFocusPlatform.scrollViews(around: $0).first }
    }

    /// Left and right stay in the row of a list. A close button or a toolbar
    /// sits over the content, so they do not go there from another row.
    private func isInOtherRow(
        _ candidate: (target: ControllerFocusTarget, frame: CGRect), current: ControllerFocusTarget,
        origin: CGRect, direction: ControllerFocusDirection
    ) -> Bool {
        guard direction.isSideways,
            candidate.frame.maxY <= origin.minY || candidate.frame.minY >= origin.maxY
        else { return false }
        if candidate.target.priority == .last, current.priority != .last { return true }
        return list(of: current).map { $0 === list(of: candidate.target) } ?? false
    }

    /// Gives the page in front its focus. A close button takes it only
    /// until content registers, unless the focus was there before.
    private func resolveFocus() {
        guard focusedTarget == nil || isFocusProvisional, let places = topScope?.places else { return }
        let candidates = reachable.filter { !leavingStep.contains($0.target.id) }
        // The second press of a double press on Back must not close the
        // sheet or answer the question that fades out.
        guard leavingStep.isEmpty || !candidates.isEmpty else { return }
        leavingStep = []
        let place =
            backIcon != nil
            ? nil
            : candidates.lazy
                .compactMap { self.page(of: $0.target) }
                .compactMap { places.object(forKey: $0) }
                .first
        guard let target = firstFocus(of: candidates, after: place) else { return }
        isFocusProvisional =
            [.last, .destructive].contains(target.priority) && target.id != place?.id
        if isFocusProvisional { focusedID = target.id } else { focus(target) }
    }

    /// The target the page last had, else the nearest to where that was,
    /// else the top-leading one on screen of the highest priority.
    private func firstFocus(
        of candidates: [(target: ControllerFocusTarget, frame: CGRect)], after place: ControllerFocusPlace?
    ) -> ControllerFocusTarget? {
        let safe = candidates.filter { $0.target.priority != .destructive }
        if let place {
            if let last = candidates.first(where: { $0.target.id == place.id }) { return last.target }
            let content = safe.filter { $0.target.priority != .last }
            return [content, safe, candidates].first { !$0.isEmpty }?.min {
                $0.frame.distance(to: place.frame) < $1.frame.distance(to: place.frame)
            }?.target
        }
        let visible = safe.filter { ControllerFocusPlatform.isOnScreen($0.target) }
        let pools = [
            candidates.filter { $0.target.priority == .first },
            visible.filter { $0.target.priority == .normal },
            visible, safe, candidates,
        ]
        return pools.first { !$0.isEmpty }?.min { Self.readsBefore($0.frame, $1.frame) }?.target
    }

    // MARK: - Back

    /// B does what a sheet's Back icon or the visible back button does, else what the page's own
    /// Back or Cancel button does, else closes the top scope the way a
    /// swipe down would.
    private func back() {
        if let backIcon {
            pressBack(backIcon)
            return
        }
        // The icon already closes the sheet while the last step fades out.
        guard leavingStep.isEmpty else { return }
        #if os(iOS)
        if ControllerFocusPlatform.popNavigation(around: focusedTarget, in: window) { return }
        if let leading = ControllerFocusPlatform.barButtons(in: window)?.leading {
            ControllerFocusPlatform.press(leading)
            return
        }
        #endif
        guard let dismiss = topScope?.dismiss, ControllerFocusPlatform.topPresentationCanDismiss(in: window)
        else { return }
        dismiss()
    }

    private var backIcon: ControllerFocusTarget? {
        reachable.first { $0.target.isBack }?.target
    }

    /// The icon stays on screen as the Close icon, so without the reset it
    /// would keep the focus that belongs to the row of the first step.
    private func pressBack(_ icon: ControllerFocusTarget) {
        leavingStep = Set(reachable.map(\.target.id))
        icon.activate()
        focusedID = nil
    }

    // MARK: - Geometry

    /// The target a move in `direction` reaches from `origin`. A candidate
    /// must start past the middle of the origin and end past its far edge,
    /// so a move never lands on a neighbor in the same row or on a card
    /// around the origin. Among those, the one with the least distance
    /// along the move wins, with three times the gap across the move
    /// added, so a target in line beats a nearer one off to the side. Left
    /// and right stay in the row while it has a target on that side.
    static func nextTarget(
        from origin: CGRect,
        direction: ControllerFocusDirection,
        candidates: [(id: ControllerFocusTargetID, frame: CGRect)]
    ) -> ControllerFocusTargetID? {
        let from = AxisRect(origin, direction)
        return candidates.compactMap {
            candidate -> (id: ControllerFocusTargetID, score: CGFloat, frame: CGRect, leavesRow: Bool)? in
            let to = AxisRect(candidate.frame, direction)
            guard to.alongMin >= from.alongMid, to.alongMax > from.alongMax else { return nil }
            let along = max(0, to.alongMin - from.alongMax)
            let across = max(0, max(from.crossMin, to.crossMin) - min(from.crossMax, to.crossMax))
            let offset = abs(from.crossMid - to.crossMid)
            return (
                candidate.id, along + 3 * across + offset / 20, candidate.frame,
                direction.isSideways && across > 0
            )
        }
        .min {
            if $0.leavesRow != $1.leavesRow { return $1.leavesRow }
            return $0.score != $1.score ? $0.score < $1.score : readsBefore($0.frame, $1.frame)
        }?
        .id
    }

    /// The nearest row that an up or down move to `destination` would skip.
    /// The only control of a row can sit at its far end, where a target of a
    /// later row that is more in line wins.
    static func rowTarget(
        from origin: CGRect, to destination: CGRect, direction: ControllerFocusDirection,
        candidates: [(id: ControllerFocusTargetID, frame: CGRect)]
    ) -> ControllerFocusTargetID? {
        guard !direction.isSideways else { return nil }
        let from = AxisRect(origin, direction)
        let end = AxisRect(destination, direction).alongMin
        func offset(_ rect: AxisRect) -> CGFloat { abs(rect.crossMid - from.crossMid) }
        return candidates.map { (id: $0.id, rect: AxisRect($0.frame, direction)) }
            .filter { $0.rect.alongMin >= from.alongMax && $0.rect.alongMax <= end }
            .min { ($0.rect.alongMin, offset($0.rect)) < ($1.rect.alongMin, offset($1.rect)) }?
            .id
    }

    /// A row can hold buttons of its own. Right or left goes from the row
    /// to the nearest button on that side, then from button to button, and
    /// from the last one back to the row.
    static func nestedTarget(
        from origin: CGRect,
        direction: ControllerFocusDirection,
        candidates: [(id: ControllerFocusTargetID, frame: CGRect)]
    ) -> ControllerFocusTargetID? {
        guard direction.isSideways else { return nil }
        func middle(_ frame: CGRect) -> CGFloat { AxisRect(frame, direction).alongMid }
        let ahead = candidates.filter { middle($0.frame) > middle(origin) }
        let inside = ahead.filter { origin.contains($0.frame) }
        if let nearest = inside.min(by: { middle($0.frame) < middle($1.frame) }) { return nearest.id }
        guard let row = ahead.first(where: { $0.frame.contains(origin) }) else { return nil }
        let siblings = candidates.filter { $0.id != row.id && row.frame.contains($0.frame) }
        return nextTarget(from: origin, direction: direction, candidates: siblings) ?? row.id
    }

    /// The far end of the origin's row, for a move past its end.
    static func wrappedTarget(
        from origin: CGRect,
        direction: ControllerFocusDirection,
        candidates: [(id: ControllerFocusTargetID, frame: CGRect)]
    ) -> ControllerFocusTargetID? {
        guard direction.isSideways else { return nil }
        return candidates.filter { $0.frame.minY < origin.midY && $0.frame.maxY > origin.midY }
            .min { AxisRect($0.frame, direction).alongMin < AxisRect($1.frame, direction).alongMin }?
            .id
    }

    /// Reading order: rows top to bottom, each row leading to trailing.
    private static func readsBefore(_ a: CGRect, _ b: CGRect) -> Bool {
        let rowTolerance: CGFloat = 8
        if abs(a.minY - b.minY) > rowTolerance { return a.minY < b.minY }
        return PlatformApplication.shared.userInterfaceLayoutDirection == .rightToLeft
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
