// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Mateo M. Additional terms apply: see ADDITIONAL-TERMS.md.

import Foundation

/// Turns what the connected controllers hold into the commands of
/// `ControllerFocus`. Each platform reads the controllers its own way.
@MainActor
final class ControllerFocusPresses {
    /// What one controller holds now.
    struct Pad {
        var buttons: Set<PadInput> = []
        /// The left stick, from -1 to 1. `y` grows up.
        var stick = (x: Float.zero, y: Float.zero)
        /// The SF Symbols of its buttons.
        let symbolNames: () -> [PadButton: String]
    }

    private let focus: ControllerFocus
    /// False while the controller belongs to the game.
    private let acceptsInput: () -> Bool
    private var held: Set<PadInput> = []
    private var heldByPad: [AnyHashable: Set<PadInput>] = [:]
    /// The pad that the last press came from, while it is connected.
    private var lastPad: AnyHashable?
    /// Where each pad's stick points while it is engaged.
    private var sticks: [AnyHashable: PadInput] = [:]
    private var repeating: (input: PadInput, at: TimeInterval)?

    /// A held direction moves again after this, then at each interval.
    private static let repeatDelay: TimeInterval = 0.4
    private static let repeatInterval: TimeInterval = 0.1
    /// A stick engages past the first value and lets go under the
    /// second, so a stick that rests near the edge does not chatter.
    private static let stickEngage: Float = 0.5
    private static let stickRelease: Float = 0.3

    init(focus: ControllerFocus, acceptsInput: @escaping () -> Bool) {
        self.focus = focus
        self.acceptsInput = acceptsInput
    }

    /// Call once a frame, with all the connected controllers. A press while
    /// the app is not active belongs to another app.
    func update(_ pads: [AnyHashable: Pad], at time: TimeInterval, isAppActive: Bool = true) {
        var pressed = Set<PadInput>()
        for (id, pad) in pads {
            sticks[id] = stickDirection(pad.stick, engaged: sticks[id])
            let inputs = pad.buttons.union([sticks[id]].compactMap { $0 })
            pressed.formUnion(inputs)
            if !inputs.isSubset(of: heldByPad[id] ?? []) {
                lastPad = id
                showSymbols(of: pad)
            }
            heldByPad[id] = inputs
        }
        let presses = PadInput.allCases.filter { pressed.contains($0) && !held.contains($0) }
        held = pressed
        // A button of the keyboard stops repeating when the keyboard closes.
        if let repeating, !held.contains(repeating.input) || !repeats(repeating.input) {
            // The other arm of a diagonal push can still be down.
            self.repeating = held.first(where: repeats).map { ($0, time + Self.repeatDelay) }
        }
        // A press during play stays the game's, even when a sheet opens
        // while the button is down.
        guard isAppActive, acceptsInput() else {
            repeating = nil
            focus.yieldToGame(afterPress: isAppActive && !presses.isEmpty)
            return
        }
        // Two arms of a D-pad pressed at once are one diagonal push.
        let directions = presses.filter(\.isDirection)
        for input in presses where !input.isDirection || input == directions.first {
            focus.handle(input.command)
            if repeats(input) { repeating = (input, time + Self.repeatDelay) }
        }
        if let repeating, presses.isEmpty, time >= repeating.at {
            focus.handle(repeating.input.command)
            self.repeating = (repeating.input, time + Self.repeatInterval)
        }
        focus.tick()
    }

    /// `remaining` is another connected controller, or nil after the last
    /// one.
    func disconnect(_ id: AnyHashable, remaining: Pad?) {
        sticks[id] = nil
        heldByPad[id] = nil
        if let lastPad, lastPad != id { return }
        lastPad = nil
        if let remaining {
            showSymbols(of: remaining)
            return
        }
        held = []
        repeating = nil
        focus.deactivate()
    }

    /// On the keyboard, X and the shoulder buttons delete and move through
    /// text. Elsewhere they must not repeat, and must not end the repeat of
    /// a held direction.
    private func repeats(_ input: PadInput) -> Bool {
        switch input {
        case .up, .down, .left, .right: true
        case .button(let button):
            focus.showsKeyboard && [.x, .leftShoulder, .rightShoulder].contains(button)
        }
    }

    private func showSymbols(of pad: Pad) {
        let names = pad.symbolNames()
        if focus.symbolNames != names { focus.symbolNames = names }
    }

    /// The stick points along its larger axis.
    private func stickDirection(_ stick: (x: Float, y: Float), engaged: PadInput?) -> PadInput? {
        let (x, y) = stick
        let direction: PadInput = abs(x) > abs(y) ? (x > 0 ? .right : .left) : (y > 0 ? .up : .down)
        let threshold = direction == engaged ? Self.stickRelease : Self.stickEngage
        return max(abs(x), abs(y)) > threshold ? direction : nil
    }
}

enum PadInput: Hashable, CaseIterable {
    case up, down, left, right
    case button(PadButton)

    static let allCases = [.up, .down, .left, .right] + PadButton.allCases.map(Self.button)

    fileprivate var command: ControllerCommand {
        switch self {
        case .up: .move(.up)
        case .down: .move(.down)
        case .left: .move(.left)
        case .right: .move(.right)
        case .button(let button): button.command
        }
    }

    fileprivate var isDirection: Bool {
        if case .button = self { return false }
        return true
    }
}

/// The buttons that do something in Empo's screens.
enum PadButton: CaseIterable {
    case a, b, x, y, leftShoulder, rightShoulder, leftTrigger, rightTrigger, menu

    fileprivate var command: ControllerCommand {
        switch self {
        case .a: .activate
        case .b: .back
        case .x: .type(.delete)
        case .y: .more
        case .leftShoulder: .type(.caretLeft)
        case .rightShoulder: .type(.caretRight)
        case .leftTrigger: .type(.shift)
        case .rightTrigger: .type(.symbols)
        case .menu: .type(.done)
        }
    }

    /// For a controller that names no symbol of its own.
    var symbolName: String {
        switch self {
        case .a: "a.circle"
        case .b: "b.circle"
        case .x: "x.circle"
        case .y: "y.circle"
        case .leftShoulder: "lb.button.roundedbottom.horizontal"
        case .rightShoulder: "rb.button.roundedbottom.horizontal"
        case .leftTrigger: "lt.button.roundedtop.horizontal"
        case .rightTrigger: "rt.button.roundedtop.horizontal"
        case .menu: "line.3.horizontal.circle"
        }
    }
}
