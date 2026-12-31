// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Mateo M. Additional terms apply: see ADDITIONAL-TERMS.md.

import GameProbe
import SwiftUI

/// Controller buttons have fixed rows. A keyboard key gets a row when
/// the user presses it.
struct BindingsView: View {
    let container: GameContainer?
    let gameTitle: String?
    let manifest: BindingMap?
    var input: SessionInput
    let actions: PlayerActionRegistry

    @Environment(\.dismiss) private var dismiss

    /// The keyboard flow is two steps and only ever one at a time:
    /// press a key, then choose what it does.
    private enum Step: Identifiable {
        case capturingKey
        case choosingTarget(BindingsCatalog.Row)

        var id: String {
            switch self {
            case .capturingKey: return "capture"
            case .choosingTarget(let row): return row.id
            }
        }
    }

    /// What moves the controller focus through this list.
    private static let focusElements: Set<String> = [
        "a", "b", "y", "dpup", "dpdown", "dpleft", "dpright", "-leftx", "+leftx", "-lefty", "+lefty",
    ]

    @State private var scope: BindingsCatalog.Scope
    @State private var step: Step?
    @State private var highlight = PressedRowHighlight()
    @State private var showResetConfirm = false
    @State private var refreshToken = UUID()
    @State private var saveRefusal: UserControlsFile.SaveRefusal?
    /// An alert does not show while the picker sheet closes, so the
    /// refusal waits for the sheet to close.
    @State private var pickerRefusal: UserControlsFile.SaveRefusal?

    private var sections: [BindingsCatalog.Section] {
        _ = refreshToken
        return BindingsCatalog.sections(
            includingOptional: input.controller.exposedOptionalElements)
    }

    private var saved: BindingsCatalog.SavedBindings {
        _ = refreshToken
        return BindingsCatalog.SavedBindings(scope: scope, manifest: manifest)
    }

    private var scopes: [BindingsCatalog.Scope] {
        [container.map(BindingsCatalog.Scope.thisGame), .allGames].compactMap { $0 }
    }

    init(
        container: GameContainer?, gameTitle: String?, manifest: BindingMap?, input: SessionInput,
        actions: PlayerActionRegistry
    ) {
        self.container = container
        self.gameTitle = gameTitle
        self.manifest = manifest
        self.input = input
        self.actions = actions
        _scope = State(initialValue: container.map(BindingsCatalog.Scope.thisGame) ?? .allGames)
    }

    var body: some View {
        let saved = self.saved
        NavigationStack {
            VStack(spacing: 0) {
                EmpoSegmentedPicker("Applies to", selection: $scope, options: scopes) {
                    Text($0.title)
                }
                .padding(.horizontal, Spacing.lg)
                .padding(.vertical, Spacing.md)

                ScrollViewReader { proxy in
                    List {
                        ForEach(sections) { section in
                            Section(section.title) {
                                ForEach(section.elements) { row in
                                    bindingRow(row, saved: saved).id(row.id)
                                }
                            }
                        }

                        if input.keyboard.hasHadKeyboardThisSession {
                            keyboardSection(saved)
                        }

                        if saved.hasOverrides {
                            Section {
                                Button("Reset to defaults", role: .destructive) {
                                    showResetConfirm = true
                                }
                            } footer: {
                                Text(BindingsCatalog.resetFooter(scope: scope))
                            }
                        }
                    }
                    .listStyle(.insetGrouped)
                    .scrollsToPressedRow(highlight, with: proxy)
                }
            }
            .navigationTitle("Controller buttons")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    SheetBarButton.done { dismiss() }
                }
            }
            .resetBindingsDialog(
                isPresented: $showResetConfirm, scope: scope, gameTitle: gameTitle, refusal: $saveRefusal
            )
            .bindingsSaveRefusalDialog($saveRefusal)
            .empoSheet(item: $step) {
                saveRefusal = pickerRefusal
                pickerRefusal = nil
            } content: { step in
                switch step {
                case .capturingKey:
                    KeyCaptureSheet()
                case .choosingTarget(let row):
                    BindingTargetPicker(
                        source: row.source,
                        current: saved.target(for: row.source),
                        scope: scope,
                        actions: actions
                    ) { target in
                        do throws(UserControlsFile.SaveRefusal) {
                            try BindingsCatalog.save(source: row.source, target: target, scope: scope)
                        } catch {
                            pickerRefusal = error
                        }
                    }
                }
            }
            .onAppear {
                input.remapListener = SessionInput.RemapListener(
                    elementPressed: { highlight.flash($0, scrolls: !Self.focusElements.contains($0)) },
                    controllersChanged: { refreshToken = UUID() },
                    keyPressed: { code in
                        if case .capturingKey = step {
                            let source = BindingSource.key(code)
                            step = .choosingTarget(
                                BindingsCatalog.Row(
                                    source: source, label: BindingsCatalog.label(for: source)))
                        } else {
                            highlight.flash(code)
                        }
                    })
            }
            .onDisappear {
                input.remapListener = nil
            }
            .onReceive(NotificationCenter.default.publisher(for: .bindingsDidChange)) { _ in
                refreshToken = UUID()
            }
        }
        .tint(.brand)
    }

    private func keyboardSection(_ saved: BindingsCatalog.SavedBindings) -> some View {
        Section {
            ForEach(saved.keyRows) { row in
                bindingRow(row, saved: saved).id(row.id)
            }
            Button {
                step = .capturingKey
            } label: {
                Label("Add a key", systemImage: "plus")
            }
        } header: {
            Text("Keyboard")
        } footer: {
            Text(
                """
                Some controllers send keyboard keys instead of buttons. Add \
                those keys here so they do what your buttons do.
                """
            )
        }
    }

    @ViewBuilder
    private func bindingRow(_ row: BindingsCatalog.Row, saved: BindingsCatalog.SavedBindings) -> some View {
        let target = saved.target(for: row.source)
        let provenance = saved.provenance(for: row.source)
        let bindingLabel = BindingsCatalog.displayName(for: target)

        Button {
            step = .choosingTarget(row)
        } label: {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: Spacing.xs) {
                    Text(row.label)
                        .foregroundStyle(.primary)
                    Text(bindingLabel)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    if let label = provenance?.label {
                        Text(label)
                            .font(.caption)
                            .foregroundStyle(.tertiary)
                    }
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.tertiary)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.empoPlain)
        .listRowBackground(highlight.background(for: row.id))
        .empoContextMenu(row.label, isEnabled: provenance == .userOverride) {
            RemoveOverrideButton(row: row, provenance: provenance, scope: scope, refusal: $saveRefusal)
        }
        // swiftlint:disable:next controller_focus_control
        .swipeActions(edge: .trailing, allowsFullSwipe: true) {
            RemoveOverrideButton(row: row, provenance: provenance, scope: scope, refusal: $saveRefusal)
        }
    }
}
