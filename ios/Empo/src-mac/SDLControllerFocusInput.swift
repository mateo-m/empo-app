// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Mateo M. Additional terms apply: see ADDITIONAL-TERMS.md.

import AppKit

/// Feeds `ControllerFocus` from every gamepad that SDL knows. A mouse
/// click, a scroll or a key press ends the use of the controller.
@MainActor
final class SDLControllerFocusInput {
    private let focus: ControllerFocus
    private lazy var presses = ControllerFocusPresses(focus: focus) { [unowned self] in isAppActive }
    private var gamepads: [SDL_JoystickID: OpaquePointer] = [:]
    /// A press that starts and ends while the main thread is busy is gone
    /// from the state of the pad. Its event is still there.
    private var pressedSinceTick: [SDL_JoystickID: Set<PadInput>] = [:]
    private var timer: Timer?
    /// SDL also reads a pad while the app is in the background. A press
    /// there is for the game or for another app.
    private var isAppActive = SDLControllers.shared.isAppActive()

    init(focus: ControllerFocus) {
        self.focus = focus
    }

    func start() {
        _ = SDLControllers.shared.addListener { [weak self] event in self?.handle(event) }
        SDLControllers.connected(gamepadsOnly: true).forEach(open)
        NSEvent.addLocalMonitorForEvents(
            matching: [.leftMouseDown, .rightMouseDown, .otherMouseDown, .scrollWheel, .keyDown]
        ) { [focus] event in
            MainActor.assumeIsolated { focus.deactivate() }
            return event
        }
        observe(NSApplication.didResignActiveNotification) { $0.appResignedActive() }
        observe(NSApplication.didBecomeActiveNotification) { $0.appBecameActive() }
    }

    private func observe(
        _ name: Notification.Name, then run: @escaping @MainActor (SDLControllerFocusInput) -> Void
    ) {
        NotificationCenter.default.addObserver(forName: name, object: nil, queue: nil) { [weak self] _ in
            MainActor.assumeIsolated { if let self { run(self) } }
        }
    }

    private func appResignedActive() {
        isAppActive = false
        tick()
        updateTimer()
    }

    private func appBecameActive() {
        // A button that is down now was pressed in the other app. This tick
        // notes it while the app still takes no input.
        SDLControllers.shared.pumpEvents()
        tick()
        isAppActive = true
        updateTimer()
    }

    private func handle(_ event: SDL_Event) {
        switch event.type {
        case SDL_EVENT_GAMEPAD_ADDED.rawValue: open(event.gdevice.which)
        case SDL_EVENT_GAMEPAD_REMOVED.rawValue: close(event.gdevice.which)
        case SDL_EVENT_GAMEPAD_BUTTON_DOWN.rawValue where isAppActive:
            let pressed = Self.buttons.first { $0.1.rawValue == Int32(event.gbutton.button) }
            if let pressed { pressedSinceTick[event.gbutton.which, default: []].insert(pressed.0) }
        default: break
        }
    }

    private func open(_ id: SDL_JoystickID) {
        guard gamepads[id] == nil, SDLControllers.isShown(id), let gamepad = SDL_OpenGamepad(id) else {
            return
        }
        gamepads[id] = gamepad
        updateTimer()
    }

    private func updateTimer() {
        guard isAppActive, !gamepads.isEmpty else {
            timer?.invalidate()
            timer = nil
            return
        }
        guard timer == nil else { return }
        let timer = Timer(timeInterval: 1.0 / 60, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.tick() }
        }
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    private func close(_ id: SDL_JoystickID) {
        guard let gamepad = gamepads.removeValue(forKey: id) else { return }
        SDL_CloseGamepad(gamepad)
        presses.disconnect(id, remaining: gamepads.values.first.map(read))
        updateTimer()
    }

    private func tick() {
        let window = NSApp.keyWindow
        if focus.window !== window {
            focus.window = window
            // A new window puts the cursor in its first text field, which
            // then has a ring next to the controller's.
            if focus.isActive { ControllerFocusPlatform.closeSystemKeyboard(in: window) }
        }
        let held = gamepads.map { id, gamepad in
            var pad = read(gamepad)
            pad.buttons.formUnion(pressedSinceTick[id] ?? [])
            return (AnyHashable(id), pad)
        }
        pressedSinceTick = [:]
        presses.update(
            Dictionary(uniqueKeysWithValues: held), at: ProcessInfo.processInfo.systemUptime)
    }

    private func read(_ gamepad: OpaquePointer) -> ControllerFocusPresses.Pad {
        var pad = ControllerFocusPresses.Pad { Self.symbolNames(of: gamepad) }
        for (input, button) in Self.buttons where SDL_GetGamepadButton(gamepad, button) {
            pad.buttons.insert(input)
        }
        for (input, trigger) in Self.triggers where Self.value(of: trigger, on: gamepad) > 0.5 {
            pad.buttons.insert(input)
        }
        // SDL's y axis grows down.
        pad.stick = (
            Self.value(of: SDL_GAMEPAD_AXIS_LEFTX, on: gamepad),
            -Self.value(of: SDL_GAMEPAD_AXIS_LEFTY, on: gamepad)
        )
        return pad
    }

    private static let buttons: [(PadInput, SDL_GamepadButton)] = [
        (.up, SDL_GAMEPAD_BUTTON_DPAD_UP), (.down, SDL_GAMEPAD_BUTTON_DPAD_DOWN),
        (.left, SDL_GAMEPAD_BUTTON_DPAD_LEFT), (.right, SDL_GAMEPAD_BUTTON_DPAD_RIGHT),
        (.button(.a), SDL_GAMEPAD_BUTTON_SOUTH), (.button(.b), SDL_GAMEPAD_BUTTON_EAST),
        (.button(.x), SDL_GAMEPAD_BUTTON_WEST), (.button(.y), SDL_GAMEPAD_BUTTON_NORTH),
        (.button(.leftShoulder), SDL_GAMEPAD_BUTTON_LEFT_SHOULDER),
        (.button(.rightShoulder), SDL_GAMEPAD_BUTTON_RIGHT_SHOULDER),
        (.button(.menu), SDL_GAMEPAD_BUTTON_START),
    ]

    private static let triggers: [(PadInput, SDL_GamepadAxis)] = [
        (.button(.leftTrigger), SDL_GAMEPAD_AXIS_LEFT_TRIGGER),
        (.button(.rightTrigger), SDL_GAMEPAD_AXIS_RIGHT_TRIGGER),
    ]

    private static func value(of axis: SDL_GamepadAxis, on gamepad: OpaquePointer) -> Float {
        max(-1, Float(SDL_GetGamepadAxis(gamepad, axis)) / Float(SDL_JOYSTICK_AXIS_MAX))
    }

    private static func symbolNames(of gamepad: OpaquePointer) -> [PadButton: String] {
        let faces: [(PadButton, SDL_GamepadButton)] = [
            (.a, SDL_GAMEPAD_BUTTON_SOUTH), (.b, SDL_GAMEPAD_BUTTON_EAST),
            (.x, SDL_GAMEPAD_BUTTON_WEST), (.y, SDL_GAMEPAD_BUTTON_NORTH),
        ]
        var names = Dictionary(uniqueKeysWithValues: PadButton.allCases.map { ($0, $0.symbolName) })
        for (button, face) in faces {
            guard let symbol = symbolName(of: SDL_GetGamepadButtonLabel(gamepad, face)) else { continue }
            names[button] = symbol
        }
        if names[.a] == "xmark.circle" {
            names[.leftShoulder] = "l1.button.roundedbottom.horizontal"
            names[.rightShoulder] = "r1.button.roundedbottom.horizontal"
            names[.leftTrigger] = "l2.button.roundedtop.horizontal"
            names[.rightTrigger] = "r2.button.roundedtop.horizontal"
        }
        return names
    }

    /// The label printed on the button. On a Nintendo controller, the
    /// bottom button is B.
    private static func symbolName(of label: SDL_GamepadButtonLabel) -> String? {
        switch label {
        case SDL_GAMEPAD_BUTTON_LABEL_A: "a.circle"
        case SDL_GAMEPAD_BUTTON_LABEL_B: "b.circle"
        case SDL_GAMEPAD_BUTTON_LABEL_X: "x.circle"
        case SDL_GAMEPAD_BUTTON_LABEL_Y: "y.circle"
        case SDL_GAMEPAD_BUTTON_LABEL_CROSS: "xmark.circle"
        case SDL_GAMEPAD_BUTTON_LABEL_CIRCLE: "circle.circle"
        case SDL_GAMEPAD_BUTTON_LABEL_SQUARE: "square.circle"
        case SDL_GAMEPAD_BUTTON_LABEL_TRIANGLE: "triangle.circle"
        default: nil
        }
    }
}
