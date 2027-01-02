// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Mateo M. Additional terms apply: see ADDITIONAL-TERMS.md.

import AppKit

/// Feeds `ControllerFocus` from every gamepad that SDL knows. A mouse
/// click, a scroll or a key press ends the use of the controller.
@MainActor
final class SDLControllerFocusInput {
    private let focus: ControllerFocus
    private let presses: ControllerFocusPresses
    private var gamepads: [SDL_JoystickID: OpaquePointer] = [:]
    /// A press that starts and ends while the main thread is busy is gone
    /// from the state of the pad. Its event is still there.
    private var pressedSinceTick: [SDL_JoystickID: Set<PadInput>] = [:]
    /// A held button that goes up and down again is a second press.
    private var releasedSinceTick: [SDL_JoystickID: Set<PadInput>] = [:]
    /// The same for a flick of the stick or a tap on a trigger.
    private var furthestSinceTick: [SDL_JoystickID: [SDL_GamepadAxis: Int16]] = [:]
    private var timer: Timer?
    private var listener: UUID?
    private var eventMonitor: Any?
    private var observers: [NSObjectProtocol] = []
    /// SDL also reads a pad while the app is in the background. A press
    /// there is for the game or for another app.
    private var isAppActive = SDLControllers.shared.isAppActive()

    init(focus: ControllerFocus, acceptsInput: @escaping () -> Bool = { true }) {
        self.focus = focus
        presses = ControllerFocusPresses(focus: focus, acceptsInput: acceptsInput)
    }

    func start() {
        listener = SDLControllers.shared.addListener { [weak self] event in self?.handle(event) }
        SDLControllers.connected(gamepadsOnly: true).forEach(open)
        eventMonitor = NSEvent.addLocalMonitorForEvents(
            matching: [.leftMouseDown, .rightMouseDown, .otherMouseDown, .scrollWheel, .keyDown]
        ) { [focus] event in
            MainActor.assumeIsolated { focus.deactivate() }
            return event
        }
        observers = [
            observe(NSApplication.didResignActiveNotification) { $0.appResignedActive() },
            observe(NSApplication.didBecomeActiveNotification) { $0.appBecameActive() },
        ]
    }

    func stop() {
        listener.map(SDLControllers.shared.removeListener)
        listener = nil
        eventMonitor.map(NSEvent.removeMonitor)
        eventMonitor = nil
        observers.forEach(NotificationCenter.default.removeObserver)
        observers = []
        gamepads.keys.forEach(close)
    }

    private func observe(
        _ name: Notification.Name, then run: @escaping @MainActor (SDLControllerFocusInput) -> Void
    ) -> NSObjectProtocol {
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
        tick()
        isAppActive = true
        updateTimer()
    }

    private func handle(_ event: SDL_Event) {
        switch event.type {
        case SDL_EVENT_GAMEPAD_ADDED.rawValue: open(event.gdevice.which)
        case SDL_EVENT_GAMEPAD_REMOVED.rawValue: close(event.gdevice.which)
        case SDL_EVENT_GAMEPAD_BUTTON_DOWN.rawValue where isAppActive:
            if let input = Self.input(of: event) {
                pressedSinceTick[event.gbutton.which, default: []].insert(input)
            }
        case SDL_EVENT_GAMEPAD_BUTTON_UP.rawValue where isAppActive:
            if let input = Self.input(of: event) {
                releasedSinceTick[event.gbutton.which, default: []].insert(input)
            }
        case SDL_EVENT_GAMEPAD_AXIS_MOTION.rawValue where isAppActive:
            let axis = SDL_GamepadAxis(rawValue: Int32(event.gaxis.axis))
            let furthest = furthestSinceTick[event.gaxis.which]?[axis] ?? 0
            if event.gaxis.value.magnitude > furthest.magnitude {
                furthestSinceTick[event.gaxis.which, default: [:]][axis] = event.gaxis.value
            }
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
        presses.disconnect(id, remaining: gamepads.first.map { read($0.value, id: $0.key) })
        updateTimer()
    }

    private func tick() {
        // SDL's state of a pad is newer than its events. A press that closes
        // a menu here must not reach the game as an event after that.
        SDLControllers.shared.pumpEvents()
        let window = NSApp.keyWindow
        if focus.window !== window {
            focus.window = window
            // A new window puts the cursor in its first text field, which
            // then has a ring next to the controller's.
            if focus.isActive { ControllerFocusPlatform.closeSystemKeyboard(in: window) }
        }
        let pads = Dictionary(
            uniqueKeysWithValues: gamepads.map { (AnyHashable($0.key), read($0.value, id: $0.key)) })
        let released = releasedSinceTick
        pressedSinceTick = [:]
        releasedSinceTick = [:]
        furthestSinceTick = [:]
        let time = ProcessInfo.processInfo.systemUptime
        if !released.isEmpty {
            var before = pads
            for (id, buttons) in released { before[id]?.buttons.subtract(buttons) }
            presses.update(before, at: time, isAppActive: isAppActive)
        }
        presses.update(pads, at: time, isAppActive: isAppActive)
    }

    private func read(_ gamepad: OpaquePointer, id: SDL_JoystickID) -> ControllerFocusPresses.Pad {
        func value(of axis: SDL_GamepadAxis) -> Float {
            let now = SDL_GetGamepadAxis(gamepad, axis)
            let furthest = furthestSinceTick[id]?[axis] ?? 0
            let value = furthest.magnitude > now.magnitude ? furthest : now
            return max(-1, Float(value) / Float(SDL_JOYSTICK_AXIS_MAX))
        }
        var pad = ControllerFocusPresses.Pad { Self.symbolNames(of: gamepad) }
        pad.buttons = pressedSinceTick[id] ?? []
        for (input, button) in Self.buttons where SDL_GetGamepadButton(gamepad, button) {
            pad.buttons.insert(input)
        }
        for (input, trigger) in Self.triggers where value(of: trigger) > 0.5 {
            pad.buttons.insert(input)
        }
        // SDL's y axis grows down.
        pad.stick = (
            value(of: SDL_GAMEPAD_AXIS_LEFTX),
            -value(of: SDL_GAMEPAD_AXIS_LEFTY)
        )
        return pad
    }

    private static func input(of event: SDL_Event) -> PadInput? {
        buttons.first { $0.1.rawValue == Int32(event.gbutton.button) }?.0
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
