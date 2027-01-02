// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Mateo M. Additional terms apply: see ADDITIONAL-TERMS.md.

#if DEBUG
import Foundation
#if os(iOS)
import GameController
#endif

/// A UI test sets `EMPO_UITEST_CONTROLLER` to `virtual` to play with a
/// virtual extended gamepad, or to `none` to play with no controller.
/// On the Mac, `unmapped` gives a virtual joystick that SDL does not
/// know, for the controller setup in Settings.
/// The test drives the virtual pad with Darwin notifications named
/// `sh.mateo.empo.uitest.pad.<command>`, one per entry in `commands`.
///
/// Every simulator publishes an MFi gamepad of its own: `backboardd`
/// creates the HID service `com.apple.SimulatorHID.GamePadService` at
/// boot, and GameController shows it as a connected `GCController`.
/// No setting removes it, so in both modes the app ignores every
/// controller except the virtual one.
///
/// iOS: GameController never lists `GCController.withExtendedGamepad()`
/// in `GCController.controllers()` or posts its connection, so this
/// type does both. macOS: the app reads pads through SDL, and the
/// virtual pad is an SDL virtual joystick.
@MainActor
enum UITestVirtualController {
    private static let mode = ProcessInfo.processInfo.environment["EMPO_UITEST_CONTROLLER"]

    private static let prefix = "sh.mateo.empo.uitest.pad."

    enum Command {
        case buttonA(pressed: Bool)
        case buttonB(pressed: Bool)
        case buttonY(pressed: Bool)
        case buttonOptions(pressed: Bool)
        case buttonX(pressed: Bool)
        case shoulder(left: Bool, pressed: Bool)
        case trigger(left: Bool, pressed: Bool)
        case buttonMenu(pressed: Bool)
        case paddle(pressed: Bool)
        case leftStick(x: Float, y: Float)
        case dpad(x: Float, y: Float)
    }

    /// The commands of one entry run in one main thread turn, so a
    /// press and its release reach the app together.
    private static let commands: [String: [Command]] = [
        "a.down": [.buttonA(pressed: true)],
        "a.up": [.buttonA(pressed: false)],
        "b.down": [.buttonB(pressed: true)],
        "b.up": [.buttonB(pressed: false)],
        "y.down": [.buttonY(pressed: true)],
        "y.up": [.buttonY(pressed: false)],
        "options.down": [.buttonOptions(pressed: true)],
        "options.up": [.buttonOptions(pressed: false)],
        "x.down": [.buttonX(pressed: true)],
        "x.up": [.buttonX(pressed: false)],
        "lb.down": [.shoulder(left: true, pressed: true)],
        "lb.up": [.shoulder(left: true, pressed: false)],
        "rb.down": [.shoulder(left: false, pressed: true)],
        "rb.up": [.shoulder(left: false, pressed: false)],
        "lt.down": [.trigger(left: true, pressed: true)],
        "lt.up": [.trigger(left: true, pressed: false)],
        "rt.down": [.trigger(left: false, pressed: true)],
        "rt.up": [.trigger(left: false, pressed: false)],
        "menu.down": [.buttonMenu(pressed: true)],
        "menu.up": [.buttonMenu(pressed: false)],
        "paddle.down": [.paddle(pressed: true)],
        "paddle.up": [.paddle(pressed: false)],
        "stick.right": [.leftStick(x: 1, y: 0)],
        "stick.upright": [.leftStick(x: 0.7, y: 0.7)],
        "stick.center": [.leftStick(x: 0, y: 0)],
        "stick.tap": [.leftStick(x: 1, y: 0), .leftStick(x: 0, y: 0)],
        // The interface reads the pad once a frame, so a D-pad press and
        // its release come as two commands.
        "dpad.up": [.dpad(x: 0, y: 1)],
        "dpad.down": [.dpad(x: 0, y: -1)],
        "dpad.left": [.dpad(x: -1, y: 0)],
        "dpad.right": [.dpad(x: 1, y: 0)],
        "dpad.center": [.dpad(x: 0, y: 0)],
    ]

    static func connectIfRequested() {
        guard mode == "virtual" || (isMac && mode == "unmapped"), !isConnected else { return }
        connect()
        for name in Array(commands.keys) + ["disconnect"] {
            CFNotificationCenterAddObserver(
                CFNotificationCenterGetDarwinNotifyCenter(), nil,
                padCommandCallback,
                (prefix + name) as CFString, nil, .deliverImmediately)
        }
    }

    fileprivate static func run(_ notification: String) {
        guard isConnected else { return }
        let name = String(notification.dropFirst(prefix.count))
        if name == "disconnect" {
            disconnect()
        } else if let commands = commands[name] {
            commands.forEach(apply)
        }
    }

    #if os(iOS)
    private static let isMac = false
    private(set) static var controller: GCController?

    private static var isConnected: Bool { controller != nil }

    static func admits(_ candidate: GCController) -> Bool {
        mode == nil || candidate === controller
    }

    private static func connect() {
        let pad = GCController.withExtendedGamepad()
        controller = pad
        NotificationCenter.default.post(name: .GCControllerDidConnect, object: pad)
    }

    private static func disconnect() {
        guard let controller else { return }
        Self.controller = nil
        NotificationCenter.default.post(name: .GCControllerDidDisconnect, object: controller)
    }

    private static func apply(_ command: Command) {
        guard let pad = controller?.extendedGamepad else { return }
        switch command {
        case .buttonA(let pressed):
            pad.buttonA.setValue(pressed ? 1 : 0)
        case .buttonB(let pressed):
            pad.buttonB.setValue(pressed ? 1 : 0)
        case .buttonY(let pressed):
            pad.buttonY.setValue(pressed ? 1 : 0)
        case .buttonOptions(let pressed):
            pad.buttonOptions?.setValue(pressed ? 1 : 0)
        case .buttonX(let pressed):
            pad.buttonX.setValue(pressed ? 1 : 0)
        case .shoulder(let left, let pressed):
            (left ? pad.leftShoulder : pad.rightShoulder).setValue(pressed ? 1 : 0)
        case .trigger(let left, let pressed):
            (left ? pad.leftTrigger : pad.rightTrigger).setValue(pressed ? 1 : 0)
        case .buttonMenu(let pressed):
            pad.buttonMenu.setValue(pressed ? 1 : 0)
        case .dpad(let x, let y):
            pad.dpad.setValueForXAxis(x, yAxis: y)
        case .paddle:
            // GameController's extended gamepad has no paddles.
            break
        case .leftStick(let x, let y):
            pad.leftThumbstick.setValueForXAxis(x, yAxis: y)
        }
    }
    #else
    private static let isMac = true
    private static var pad: SDLVirtualPad?

    private static var isConnected: Bool { pad != nil }

    /// Physical pads stay hidden while a virtual pad is attached, so
    /// they cannot add input to a test.
    static func admits(_ candidate: SDL_JoystickID) -> Bool {
        SDLVirtualPad.attached.isEmpty ? mode == nil : SDLVirtualPad.attached.contains(candidate)
    }

    private static func connect() {
        pad = SDLVirtualPad(name: "Empo UI Test Pad", isRecognized: mode != "unmapped")
    }

    private static func disconnect() {
        pad?.detach()
        pad = nil
    }

    private static func apply(_ command: Command) {
        pad?.apply(command)
    }
    #endif
}

private func padCommandCallback(
    _: CFNotificationCenter?, _: UnsafeMutableRawPointer?, name: CFNotificationName?,
    _: UnsafeRawPointer?, _: CFDictionary?
) {
    guard let name = name?.rawValue as String? else { return }
    // The Darwin center calls back on the main thread.
    MainActor.assumeIsolated { UITestVirtualController.run(name) }
}

#if os(macOS)
/// An SDL virtual joystick with each gamepad button and axis. A
/// recognized pad gets an SDL mapping where button and axis numbers are
/// the gamepad button and axis numbers. Another pad gets no mapping.
@MainActor
final class SDLVirtualPad {
    private(set) static var attached: Set<SDL_JoystickID> = []

    let id: SDL_JoystickID
    private let joystick: OpaquePointer?

    init(name: String, isRecognized: Bool) {
        _ = SDLControllers.shared
        var desc = SDL_VirtualJoystickDesc()
        // What the SDL_INIT_INTERFACE macro does. Swift cannot call it.
        desc.version = UInt32(MemoryLayout<SDL_VirtualJoystickDesc>.size)
        desc.type = UInt16((isRecognized ? SDL_JOYSTICK_TYPE_GAMEPAD : SDL_JOYSTICK_TYPE_UNKNOWN).rawValue)
        desc.naxes = UInt16(SDL_GAMEPAD_AXIS_COUNT.rawValue)
        desc.nbuttons = UInt16(SDL_GAMEPAD_BUTTON_COUNT.rawValue)
        // SDL copies the name.
        id = name.withCString { name in
            desc.name = name
            return SDL_AttachVirtualJoystick(&desc)
        }
        joystick = SDL_OpenJoystick(id)
        Self.attached.insert(id)
        // SDL takes the first value of an axis as its rest value. A
        // virtual joystick sends a value only when it changes.
        let triggers = [SDL_GAMEPAD_AXIS_LEFT_TRIGGER, SDL_GAMEPAD_AXIS_RIGHT_TRIGGER].map {
            Int32($0.rawValue)
        }
        for axis in 0..<Int32(desc.naxes) {
            SDL_SetJoystickVirtualAxis(
                joystick, axis, triggers.contains(axis) ? Int16(SDL_JOYSTICK_AXIS_MIN) : 0)
        }
        SDL_UpdateJoysticks()
    }

    func apply(_ command: UITestVirtualController.Command) {
        switch command {
        case .buttonA(let pressed):
            SDL_SetJoystickVirtualButton(joystick, Int32(SDL_GAMEPAD_BUTTON_SOUTH.rawValue), pressed)
        case .buttonB(let pressed):
            SDL_SetJoystickVirtualButton(joystick, Int32(SDL_GAMEPAD_BUTTON_EAST.rawValue), pressed)
        case .buttonY(let pressed):
            SDL_SetJoystickVirtualButton(joystick, Int32(SDL_GAMEPAD_BUTTON_NORTH.rawValue), pressed)
        case .buttonOptions(let pressed):
            SDL_SetJoystickVirtualButton(joystick, Int32(SDL_GAMEPAD_BUTTON_BACK.rawValue), pressed)
        case .buttonX(let pressed):
            SDL_SetJoystickVirtualButton(joystick, Int32(SDL_GAMEPAD_BUTTON_WEST.rawValue), pressed)
        case .shoulder(let left, let pressed):
            let button = left ? SDL_GAMEPAD_BUTTON_LEFT_SHOULDER : SDL_GAMEPAD_BUTTON_RIGHT_SHOULDER
            SDL_SetJoystickVirtualButton(joystick, Int32(button.rawValue), pressed)
        case .trigger(let left, let pressed):
            let axis = left ? SDL_GAMEPAD_AXIS_LEFT_TRIGGER : SDL_GAMEPAD_AXIS_RIGHT_TRIGGER
            SDL_SetJoystickVirtualAxis(
                joystick, Int32(axis.rawValue),
                Int16(pressed ? SDL_JOYSTICK_AXIS_MAX : SDL_JOYSTICK_AXIS_MIN))
        case .buttonMenu(let pressed):
            SDL_SetJoystickVirtualButton(joystick, Int32(SDL_GAMEPAD_BUTTON_START.rawValue), pressed)
        case .dpad(let x, let y):
            let arms: [(SDL_GamepadButton, Bool)] = [
                (SDL_GAMEPAD_BUTTON_DPAD_UP, y > 0), (SDL_GAMEPAD_BUTTON_DPAD_DOWN, y < 0),
                (SDL_GAMEPAD_BUTTON_DPAD_LEFT, x < 0), (SDL_GAMEPAD_BUTTON_DPAD_RIGHT, x > 0),
            ]
            for (button, pressed) in arms {
                SDL_SetJoystickVirtualButton(joystick, Int32(button.rawValue), pressed)
            }
        case .paddle(let pressed):
            SDL_SetJoystickVirtualButton(joystick, Int32(SDL_GAMEPAD_BUTTON_LEFT_PADDLE1.rawValue), pressed)
        case .leftStick(let x, let y):
            // SDL's y axis grows down.
            SDL_SetJoystickVirtualAxis(
                joystick, Int32(SDL_GAMEPAD_AXIS_LEFTX.rawValue), Int16(x * Float(SDL_JOYSTICK_AXIS_MAX)))
            SDL_SetJoystickVirtualAxis(
                joystick, Int32(SDL_GAMEPAD_AXIS_LEFTY.rawValue), Int16(-y * Float(SDL_JOYSTICK_AXIS_MAX)))
        }
        // A virtual joystick keeps only its newest values until SDL
        // reads it. The read puts this command in the event queue, as
        // SDL does with each report of a real pad.
        SDL_UpdateJoysticks()
    }

    func detach() {
        Self.attached.remove(id)
        SDL_CloseJoystick(joystick)
        SDL_DetachVirtualJoystick(id)
    }
}
#endif
#endif
