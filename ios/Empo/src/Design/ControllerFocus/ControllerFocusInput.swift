// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Mateo M. Additional terms apply: see ADDITIONAL-TERMS.md.

import GameController
import QuartzCore
import UIKit

/// Feeds `ControllerFocus` from every connected controller. It reads
/// each pad's state once a frame and sets no element handlers, because
/// `GameControllerReader` owns those during play.
@MainActor
final class ControllerFocusInput: NSObject {
    private let focus: ControllerFocus
    /// False while the controller belongs to the game.
    private let acceptsInput: () -> Bool
    private var pads: [ObjectIdentifier: GCController] = [:]
    private var link: CADisplayLink?
    private var held: Set<PadInput> = []
    private var heldByPad: [ObjectIdentifier: Set<PadInput>] = [:]
    /// Where each pad's stick points while it is engaged.
    private var sticks: [ObjectIdentifier: PadInput] = [:]
    private var repeating: (input: PadInput, at: CFTimeInterval)?
    private var observers: [NSObjectProtocol] = []

    /// A held direction moves again after this, then at each interval.
    private static let repeatDelay: CFTimeInterval = 0.4
    private static let repeatInterval: CFTimeInterval = 0.1
    /// A stick engages past the first value and lets go under the
    /// second, so a stick that rests near the edge does not chatter.
    private static let stickEngage: Float = 0.5
    private static let stickRelease: Float = 0.3

    init(focus: ControllerFocus, acceptsInput: @escaping () -> Bool) {
        self.focus = focus
        self.acceptsInput = acceptsInput
    }

    func start() {
        observers = [
            NotificationCenter.default.addObserver(
                forName: .GCControllerDidConnect, object: nil, queue: .main
            ) { [weak self] note in
                guard let pad = note.object as? GCController else { return }
                MainActor.assumeIsolated { self?.connect(pad) }
            },
            NotificationCenter.default.addObserver(
                forName: .GCControllerDidDisconnect, object: nil, queue: .main
            ) { [weak self] note in
                guard let pad = note.object as? GCController else { return }
                MainActor.assumeIsolated { self?.disconnect(pad) }
            },
        ]
        var connected = GCController.controllers()
        #if DEBUG
        connected += [UITestVirtualController.controller].compactMap { $0 }
        #endif
        connected.forEach(connect)
    }

    /// The display link keeps this object alive until then.
    func stop() {
        observers.forEach(NotificationCenter.default.removeObserver)
        observers = []
        pads.values.forEach(disconnect)
    }

    private func connect(_ pad: GCController) {
        #if DEBUG
        guard UITestVirtualController.admits(pad) else { return }
        #endif
        pads[ObjectIdentifier(pad)] = pad
        guard link == nil else { return }
        let link = CADisplayLink(target: self, selector: #selector(tick))
        link.preferredFrameRateRange = CAFrameRateRange(minimum: 30, maximum: 60, preferred: 60)
        link.add(to: .main, forMode: .common)
        self.link = link
    }

    private func disconnect(_ pad: GCController) {
        pads[ObjectIdentifier(pad)] = nil
        sticks[ObjectIdentifier(pad)] = nil
        heldByPad[ObjectIdentifier(pad)] = nil
        if let other = pads.values.first { nameMore(on: other) }
        guard pads.isEmpty else { return }
        link?.invalidate()
        link = nil
        held = []
        repeating = nil
        focus.deactivate()
    }

    @objc private func tick(_ link: CADisplayLink) {
        var pressed = Set<PadInput>()
        for (id, pad) in pads {
            let inputs = read(pad.physicalInputProfile, of: id)
            pressed.formUnion(inputs)
            if !inputs.isSubset(of: heldByPad[id] ?? []) { nameMore(on: pad) }
            heldByPad[id] = inputs
        }
        let presses = PadInput.allCases.filter { pressed.contains($0) && !held.contains($0) }
        held = pressed
        if let repeating, !held.contains(repeating.input) {
            // The other arm of a diagonal push can still be down.
            self.repeating = held.first(where: \.repeats).map { ($0, link.timestamp + Self.repeatDelay) }
        }
        // A press during play stays the game's, even when a sheet opens
        // while the button is down.
        guard acceptsInput() else {
            repeating = nil
            focus.yieldToGame()
            return
        }
        // Two arms of a D-pad pressed at once are one diagonal push.
        let directions = presses.filter(\.repeats)
        for input in presses where !input.repeats || input == directions.first {
            focus.handle(input.command)
            if input.repeats { repeating = (input, link.timestamp + Self.repeatDelay) }
        }
        if let repeating, presses.isEmpty, link.timestamp >= repeating.at {
            focus.handle(repeating.input.command)
            self.repeating = (repeating.input, link.timestamp + Self.repeatInterval)
        }
        focus.tick()
    }

    private func nameMore(on pad: GCController) {
        let name = pad.physicalInputProfile.buttons[GCInputButtonY]?.sfSymbolsName ?? "y.circle"
        if focus.moreSymbolName != name { focus.moreSymbolName = name }
    }

    private func read(_ profile: GCPhysicalInputProfile, of pad: ObjectIdentifier) -> Set<PadInput> {
        var pressed = Set<PadInput>()
        if let dpad = profile.dpads[GCInputDirectionPad] {
            if dpad.up.isPressed { pressed.insert(.up) }
            if dpad.down.isPressed { pressed.insert(.down) }
            if dpad.left.isPressed { pressed.insert(.left) }
            if dpad.right.isPressed { pressed.insert(.right) }
        }
        if let stick = profile.dpads[GCInputLeftThumbstick] {
            sticks[pad] = stickDirection(stick, engaged: sticks[pad])
            if let direction = sticks[pad] { pressed.insert(direction) }
        }
        for input in PadInput.buttons {
            if let name = input.buttonName, profile.buttons[name]?.isPressed == true { pressed.insert(input) }
        }
        return pressed
    }

    /// The stick points along its larger axis.
    private func stickDirection(_ stick: GCControllerDirectionPad, engaged: PadInput?) -> PadInput? {
        let x = stick.xAxis.value
        let y = stick.yAxis.value
        let direction: PadInput = abs(x) > abs(y) ? (x > 0 ? .right : .left) : (y > 0 ? .up : .down)
        let threshold = direction == engaged ? Self.stickRelease : Self.stickEngage
        return max(abs(x), abs(y)) > threshold ? direction : nil
    }
}

private enum PadInput: CaseIterable {
    case up, down, left, right, a, b, y

    static let buttons: [PadInput] = [.a, .b, .y]

    var command: ControllerCommand {
        switch self {
        case .up: .move(.up)
        case .down: .move(.down)
        case .left: .move(.left)
        case .right: .move(.right)
        case .a: .activate
        case .b: .back
        case .y: .more
        }
    }

    var repeats: Bool {
        if case .move = command { return true }
        return false
    }

    var buttonName: String? {
        switch self {
        case .a: GCInputButtonA
        case .b: GCInputButtonB
        case .y: GCInputButtonY
        case .up, .down, .left, .right: nil
        }
    }
}
