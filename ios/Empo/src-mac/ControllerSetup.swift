// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Mateo M. Additional terms apply: see ADDITIONAL-TERMS.md.

import SwiftUI

struct ControllerSetupSection: View {
    @State private var controllers = ConnectedControllers()
    @State private var settingUp: ConnectedControllers.Controller?

    var body: some View {
        Section {
            if controllers.all.isEmpty {
                Text("No controller connected")
                    .foregroundStyle(.secondary)
            }
            ForEach(controllers.all) { controller in
                LabeledContent {
                    Button("Set Up…") { settingUp = controller }
                } label: {
                    Text(controller.name)
                    if !controller.isRecognized {
                        Text("Not recognized")
                    }
                }
            }
        } header: {
            Text("Controllers")
        } footer: {
            Text(
                "If a controller isn’t recognized or its buttons are mixed up, set it up by pressing each button."
            )
        }
        .onAppear { controllers.start() }
        .onDisappear { controllers.stop() }
        .onChange(of: controllers.all) {
            if let settingUp, !controllers.all.contains(where: { $0.id == settingUp.id }) {
                self.settingUp = nil
            }
        }
        .empoSheet(item: $settingUp) { controller in
            ControllerSetupSheet(setup: ControllerSetup(controller: controller))
        }
    }
}

@MainActor @Observable
final class ConnectedControllers {
    struct Controller: Identifiable, Hashable {
        let id: SDL_JoystickID
        let guid: String
        let name: String
        let isRecognized: Bool
    }

    private(set) var all: [Controller] = []
    @ObservationIgnored private var listener: UUID?

    func start() {
        guard listener == nil else { return }
        listener = SDLControllers.shared.addListener { [weak self] event in
            switch event.type {
            case SDL_EVENT_JOYSTICK_ADDED.rawValue, SDL_EVENT_JOYSTICK_REMOVED.rawValue,
                SDL_EVENT_GAMEPAD_ADDED.rawValue:
                self?.refresh()
            default:
                break
            }
        }
        refresh()
    }

    func stop() {
        if let listener {
            SDLControllers.shared.removeListener(listener)
        }
        listener = nil
    }

    private func refresh() {
        all = SDLControllers.connected(gamepadsOnly: false).map {
            Controller(
                id: $0, guid: SDLControllers.guid(of: $0),
                name: SDL_GetJoystickNameForID($0).map { String(cString: $0) }
                    ?? String(localized: "Controller"),
                isRecognized: SDL_IsGamepad($0))
        }
    }
}

/// Asks for each button of the button list in turn, and saves what the
/// user pressed as an SDL gamepad mapping.
@MainActor @Observable
final class ControllerSetup {
    /// One control of the raw joystick, in the terms of an SDL mapping.
    enum Input: Hashable {
        case button(Int32)
        case hat(Int32, direction: UInt8)
        case axis(Int32, positive: Bool, rest: Int16)

        /// An axis that rests at one end is a trigger. SDL reads it
        /// over its full range.
        var mappingValue: String {
            switch self {
            case .button(let index):
                "b\(index)"
            case .hat(let index, let direction):
                "h\(index).\(direction)"
            case .axis(let index, _, let rest) where rest < Int16.min / 2:
                "a\(index)"
            case .axis(let index, _, let rest) where rest > Int16.max / 2:
                "a\(index)~"
            case .axis(let index, let positive, _):
                "\(positive ? "+" : "-")a\(index)"
            }
        }

        /// Two steps can't share one control. A stick axis gives one
        /// control for each direction, and a trigger gives one.
        var control: String {
            mappingValue.trimmingCharacters(in: ["~"])
        }
    }

    let controller: ConnectedControllers.Controller
    /// The paddles and the touchpad are steps for every controller. A
    /// mapping can lack a control that the controller has, and a saved
    /// setup replaces the whole mapping.
    let steps = BindingsCatalog.sections(includingOptional: BindingsCatalog.optionalElements)
        .flatMap(\.elements)
    private(set) var stepIndex = 0
    private(set) var inputs: [String: Input] = [:]
    private(set) var saveFailed = false
    /// The controller saved or canceled the setup.
    private(set) var isFinished = false

    @ObservationIgnored private var joystick: OpaquePointer?
    @ObservationIgnored private var listener: UUID?
    /// The controls that are pressed now. A step waits until the user
    /// lets go of the control of the step before.
    @ObservationIgnored private var held: Set<String> = []
    @ObservationIgnored private var hold: (control: String, task: Task<Void, Never>)?

    init(controller: ConnectedControllers.Controller) {
        self.controller = controller
    }

    var step: BindingsCatalog.Row? { steps.indices.contains(stepIndex) ? steps[stepIndex] : nil }

    /// Whether A and B can answer for the sheet.
    var hasConfirmAndCancel: Bool { inputs["a"] != nil && inputs["b"] != nil }

    func start() {
        guard listener == nil else { return }
        // SDL sends the input events of a joystick only while it is open.
        guard let opened = SDL_OpenJoystick(controller.id) else {
            NSLog("[controller-setup] cannot open the controller")
            return
        }
        joystick = opened
        listener = SDLControllers.shared.addListener { [weak self] in self?.handle($0) }
    }

    func stop() {
        if let listener {
            SDLControllers.shared.removeListener(listener)
        }
        listener = nil
        hold?.task.cancel()
        SDL_CloseJoystick(joystick)
        joystick = nil
    }

    func skip() {
        guard let step else { return }
        hold?.task.cancel()
        inputs[step.id] = nil
        stepIndex += 1
    }

    func back() {
        guard stepIndex > 0 else { return }
        hold?.task.cancel()
        saveFailed = false
        stepIndex -= 1
        if let step { inputs[step.id] = nil }
    }

    func save() {
        let name = controller.name.replacingOccurrences(of: ",", with: " ")
        let fields = steps.compactMap { step in inputs[step.id].map { "\(step.id):\($0.mappingValue)" } }
        do {
            try SDLControllers.shared.save(
                mapping: ([controller.guid, name] + fields + ["platform:Mac OS X", ""]).joined(separator: ",")
            )
            GameLauncher.shared.sendLiveSettings()
            isFinished = true
        } catch {
            NSLog("[controllers] cannot save the setup: %@", "\(error)")
            saveFailed = true
        }
    }

    private func handle(_ event: SDL_Event) {
        switch event.type {
        case SDL_EVENT_JOYSTICK_BUTTON_DOWN.rawValue where event.jbutton.which == controller.id:
            press(.button(Int32(event.jbutton.button)))
        case SDL_EVENT_JOYSTICK_BUTTON_UP.rawValue where event.jbutton.which == controller.id:
            release(.button(Int32(event.jbutton.button)))
        case SDL_EVENT_JOYSTICK_HAT_MOTION.rawValue where event.jhat.which == controller.id:
            let hat = Int32(event.jhat.hat)
            for direction: UInt8 in [1, 2, 4, 8] where event.jhat.value & direction == 0 {
                release(.hat(hat, direction: direction))
            }
            // A diagonal is two directions at once. It can't tell the
            // step which one the user means.
            if [1, 2, 4, 8].contains(event.jhat.value) {
                press(.hat(hat, direction: event.jhat.value))
            }
        case SDL_EVENT_JOYSTICK_AXIS_MOTION.rawValue where event.jaxis.which == controller.id:
            moveAxis(Int32(event.jaxis.axis), to: event.jaxis.value)
        default:
            break
        }
    }

    private func moveAxis(_ axis: Int32, to value: Int16) {
        var rest: Int16 = 0
        _ = SDL_GetJoystickAxisInitialState(joystick, axis, &rest)
        let offset = Int(value) - Int(rest)
        if abs(offset) < Int(Int16.max) / 4 {
            release(.axis(axis, positive: true, rest: rest))
            release(.axis(axis, positive: false, rest: rest))
        } else if abs(offset) > Int(Int16.max) / 2 {
            press(.axis(axis, positive: offset > 0, rest: rest))
        }
    }

    private func press(_ input: Input) {
        let wasIdle = held.isEmpty
        held.insert(input.control)
        guard wasIdle, SDLControllers.shared.isAppActive() else { return }
        let known = inputs.first { $0.value.control == input.control }?.key
        guard let step else {
            if known == "a" { save() } else if known == "b" { isFinished = true }
            return
        }
        switch known {
        case nil:
            inputs[step.id] = input
            stepIndex += 1
        case "a": wait(forHoldOf: input.control) { [self] in skip() }
        case "b": wait(forHoldOf: input.control) { [self] in isFinished = true }
        default: break
        }
    }

    private func release(_ input: Input) {
        held.remove(input.control)
        if hold?.control == input.control { hold?.task.cancel() }
    }

    /// During a step a short press is an answer, so the controller has only
    /// a hold left to skip the step or to cancel.
    private func wait(forHoldOf control: String, then action: @escaping () -> Void) {
        hold?.task.cancel()
        let task = Task {
            try? await Task.sleep(for: .seconds(0.8))
            guard !Task.isCancelled, SDLControllers.shared.isAppActive() else { return }
            action()
        }
        hold = (control, task)
    }
}

struct ControllerSetupSheet: View {
    @State var setup: ControllerSetup
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: 20) {
            Text("Set Up \(setup.controller.name)")
                .font(.headline)

            if let step = setup.step {
                VStack(spacing: 8) {
                    Text("Press this on your controller:")
                        .foregroundStyle(.secondary)
                    Text(step.label)
                        .font(.title2.weight(.semibold))
                    Text("\(setup.stepIndex + 1) of \(setup.steps.count)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .monospacedDigit()
                    if setup.hasConfirmAndCancel {
                        Text("If your controller doesn’t have it, hold A to skip. Hold B to cancel.")
                            .font(.callout)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                    }
                }
                .frame(maxWidth: .infinity, minHeight: 110)
            } else {
                VStack(spacing: 8) {
                    Text("That’s every button.")
                        .font(.title2.weight(.semibold))
                    Text("Save to use this setup in your games.")
                        .foregroundStyle(.secondary)
                    if setup.hasConfirmAndCancel {
                        Text("Press A to save or B to cancel.")
                            .foregroundStyle(.secondary)
                    }
                    if setup.saveFailed {
                        Text("Couldn’t save the setup. Try again.")
                            .foregroundStyle(.red)
                    }
                }
                .frame(maxWidth: .infinity, minHeight: 110)
            }

            HStack {
                Button("Cancel", role: .cancel) { dismiss() }
                    .keyboardShortcut(.cancelAction)
                Spacer()
                Button("Back") { setup.back() }
                    .disabled(setup.stepIndex == 0)
                if setup.step != nil {
                    Button(
                        String(
                            localized: "controller-setup.skip", defaultValue: "Skip",
                            comment: "Moves to the next button of the controller setup.")
                    ) { setup.skip() }
                } else {
                    Button("Save", action: setup.save)
                        .keyboardShortcut(.defaultAction)
                        .disabled(setup.inputs.isEmpty)
                }
            }
        }
        .padding(20)
        .frame(width: 380)
        .onChange(of: setup.isFinished) { dismiss() }
        .onAppear {
            ControllerPressListener.shared.setupSheetAppeared()
            ControllerFocus.shared.pauses += 1
            setup.start()
        }
        .onDisappear {
            setup.stop()
            ControllerFocus.shared.pauses -= 1
            ControllerPressListener.shared.setupSheetDisappeared()
        }
    }
}
