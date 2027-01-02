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
    private let presses: ControllerFocusPresses
    private var pads: [ObjectIdentifier: GCController] = [:]
    private var link: CADisplayLink?
    private var observers: [NSObjectProtocol] = []

    init(focus: ControllerFocus, acceptsInput: @escaping () -> Bool) {
        presses = ControllerFocusPresses(focus: focus, acceptsInput: acceptsInput)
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
        presses.disconnect(ObjectIdentifier(pad), remaining: pads.values.first.map(read))
        guard pads.isEmpty else { return }
        link?.invalidate()
        link = nil
    }

    @objc private func tick(_ link: CADisplayLink) {
        let held = pads.map { (AnyHashable($0.key), read($0.value)) }
        presses.update(
            Dictionary(uniqueKeysWithValues: held), at: link.timestamp,
            isAppActive: UIApplication.shared.applicationState == .active)
    }

    private func read(_ controller: GCController) -> ControllerFocusPresses.Pad {
        let profile = controller.physicalInputProfile
        var pad = ControllerFocusPresses.Pad { Self.symbolNames(of: profile) }
        if let dpad = profile.dpads[GCInputDirectionPad] {
            if dpad.up.isPressed { pad.buttons.insert(.up) }
            if dpad.down.isPressed { pad.buttons.insert(.down) }
            if dpad.left.isPressed { pad.buttons.insert(.left) }
            if dpad.right.isPressed { pad.buttons.insert(.right) }
        }
        if let stick = profile.dpads[GCInputLeftThumbstick] {
            pad.stick = (stick.xAxis.value, stick.yAxis.value)
        }
        for button in PadButton.allCases where profile.buttons[button.name]?.isPressed == true {
            pad.buttons.insert(.button(button))
        }
        return pad
    }

    private static func symbolNames(of profile: GCPhysicalInputProfile) -> [PadButton: String] {
        Dictionary(
            uniqueKeysWithValues: PadButton.allCases.map { button in
                (button, profile.buttons[button.name]?.sfSymbolsName ?? button.symbolName)
            })
    }
}

extension PadButton {
    fileprivate var name: String {
        switch self {
        case .a: GCInputButtonA
        case .b: GCInputButtonB
        case .x: GCInputButtonX
        case .y: GCInputButtonY
        case .leftShoulder: GCInputLeftShoulder
        case .rightShoulder: GCInputRightShoulder
        case .leftTrigger: GCInputLeftTrigger
        case .rightTrigger: GCInputRightTrigger
        case .menu: GCInputButtonMenu
        }
    }
}
