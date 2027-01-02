// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Mateo M. Additional terms apply: see ADDITIONAL-TERMS.md.

import GameProbe
import SwiftUI

// MARK: - Picker

struct LayoutProfilePickerSheet: View {
    let container: GameContainer

    @Environment(\.dismiss) private var dismiss
    @State private var pin: LayoutPin = .followChain
    @State private var profiles: [String] = []
    @State private var gameShipsLayout = false
    @State private var automaticResolution = ""
    @State private var searchText = ""

    private var visibleProfiles: [String] {
        LayoutProfilesManager.filtered(profiles, query: searchText)
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    row(
                        label: String(
                            localized: "Automatic",
                            comment: "Layout profile choice that picks a layout on its own."),
                        detail: automaticResolution,
                        target: .followChain
                    )
                    if gameShipsLayout {
                        row(label: gameLayoutLabel, detail: nil, target: .gameLayout)
                    }
                    if LayoutProfilesManager.defaultProfileName != nil {
                        row(label: String(localized: "Default profile"), detail: nil, target: .defaultProfile)
                    }
                } footer: {
                    Text(
                        "Automatic tries the game's own layout, then your default profile, then the Empo default."
                    )
                }

                if !profiles.isEmpty {
                    Section {
                        SearchField("Search profiles", text: $searchText)
                            .listRowInsets(EdgeInsets())
                            .listRowBackground(Color.clear)
                    }
                    Section("Profiles") {
                        ForEach(visibleProfiles, id: \.self) { name in
                            row(label: name, detail: nil, target: .profile(name))
                        }
                    }
                }
            }
            .scrollsToSelection(pin, rowCount: profiles.count)
            .overlay { NoProfileFound(search: searchText, found: visibleProfiles) }
            .navigationTitle("Layout profile")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    SheetBarButton.done { dismiss() }
                }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .onAppear(perform: reload)
    }

    private var gameLayoutLabel: String {
        String(localized: "Game layout", comment: "The control layout that a game ships with.")
    }

    private func reload() {
        let store = LayoutProfilesManager.store
        pin = store.loadPin(forGameFolder: container.url).pin
        profiles = store.listProfiles()
        let ambient = LayoutResolution.resolve(
            pin: .followChain,
            gameRoot: container.gameURL,
            store: store,
            defaultProfileName: LayoutProfilesManager.defaultProfileName,
            metrics: .reference)
        // The game layout comes before the default profile in the
        // chain, so the game has a layout exactly when the chain
        // without a pin picks it.
        gameShipsLayout = ambient.provenance == .gameLayout
        switch ambient.provenance {
        case .gameLayout:
            automaticResolution = gameLayoutLabel
        case .defaultProfile(let name):
            automaticResolution = name
        default:
            automaticResolution = String(
                localized: "Empo default", comment: "The control layout that Empo ships with.")
        }
    }

    private func row(label: String, detail: String?, target: LayoutPin) -> some View {
        Button {
            guard pin != target else { return }
            do {
                try LayoutProfilesManager.writePin(target, for: container, from: nil)
                pin = target
            } catch {
                NSLog("layout pin: write failed for \(container.id): \(error)")
            }
        } label: {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(label)
                    if let detail, !detail.isEmpty {
                        Text(detail)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                Spacer()
                if pin == target {
                    Image(systemName: "checkmark")
                        .foregroundStyle(.brand)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.empoPlain)
        .controllerFocusPriority(pin == target ? .first : .normal)
        .id(target)
    }
}

private struct NoProfileFound: View {
    let search: String
    let found: [String]

    var body: some View {
        if found.isEmpty, !search.trimmingCharacters(in: .whitespaces).isEmpty {
            ContentUnavailableView.search(text: search)
        }
    }
}

// MARK: - Manager

struct LayoutProfilesSettingsView: View {
    @Environment(\.controlsLayout) private var playerLayout
    @State private var profiles: [String] = []
    @State private var defaultName: String?
    @State private var renaming: ProfileName?
    @State private var deleting: ProfileName?
    @State private var deletingDefault: ProfileName?
    @State private var showCreateSheet = false
    @State private var searchText = ""

    private var visibleProfiles: [String] {
        LayoutProfilesManager.filtered(profiles, query: searchText)
    }

    var body: some View {
        List {
            if profiles.isEmpty {
                Section {
                    Text("No profiles yet. Edit a game's controls, or create a profile here.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }

            if !profiles.isEmpty {
                Section {
                    SearchField("Search profiles", text: $searchText)
                        .listRowInsets(EdgeInsets())
                        .listRowBackground(Color.clear)
                }
            }

            if searchText.trimmingCharacters(in: .whitespaces).isEmpty {
                Section {
                    EmpoNavigationLink {
                        BuiltinLayoutViewerView(keys: playerLayout.gameKeys)
                    } label: {
                        HStack {
                            Text("Empo default")
                            Spacer()
                            Image(systemName: "lock.fill")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                } header: {
                    Text("Built-in profile")
                } footer: {
                    Text("Empo comes with this layout. Games use it when nothing else applies.")
                }
            }

            // The ForEach must be the direct content of one section,
            // so that List makes and compares the rows lazily. Other
            // shapes stutter on a long list.
            if !visibleProfiles.isEmpty {
                Section("Custom profiles") {
                    ForEach(visibleProfiles, id: \.self) { name in
                        profileRow(name)
                    }
                }
            }
        }
        .overlay { NoProfileFound(search: searchText, found: visibleProfiles) }
        .navigationTitle("Layout profiles")
        .animation(.default, value: visibleProfiles)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button("Create profile", systemImage: "plus") { showCreateSheet = true }
            }
        }
        .onAppear(perform: reload)
        .empoSheet(isPresented: $showCreateSheet) { NewProfileSheet(onCreate: reload) }
        .empoSheet(item: $renaming) { profile in
            RenameProfileSheet(profile: profile.id) { _ in reload() }
        }
        .empoDialog(item: $deleting) { profile in
            EmpoDialog(
                "Delete \(profile.id)?", emblem: "trash", message: Text(deleteMessage(for: profile.id))
            ) {
                Button("Cancel", role: .cancel) {}
                Button("Delete", role: .destructive) { delete(profile.id, successor: nil) }
            }
        }
        .empoSheet(item: $deletingDefault) { profile in
            DeleteDefaultProfileSheet(
                profile: profile.id, message: deleteMessage(for: profile.id),
                successors: profiles.filter { $0 != profile.id }
            ) { successor in
                delete(profile.id, successor: successor)
            }
        }
    }

    private func deleteMessage(for name: String) -> LocalizedStringResource {
        let count = LayoutProfilesManager.store.gamesPinned(to: name).count
        guard count > 0 else { return "No game uses it. You can't undo this." }
        return "\(count) games use it and will switch to Automatic. You can't undo this."
    }

    private func reload() {
        profiles = LayoutProfilesManager.store.listProfiles()
        // Without profiles the list hides the search field, and a search
        // would still hide the built-in profile.
        if profiles.isEmpty { searchText = "" }
        defaultName = LayoutProfilesManager.defaultProfileName
    }

    private func profileRow(_ name: String) -> some View {
        EmpoNavigationLink {
            LayoutProfileEditorView(profileName: name, keys: playerLayout.gameKeys)
        } label: {
            HStack {
                Text(name)
                Spacer()
                if defaultName == name {
                    Text("Default")
                        .font(.caption)
                        .foregroundStyle(.brand)
                }
            }
        }
        .empoContextMenu(name) {
            if defaultName != name {
                Button("Set as default") {
                    LayoutProfilesManager.defaultProfileName = name
                    reload()
                }
            } else {
                Button("Clear default") {
                    LayoutProfilesManager.defaultProfileName = nil
                    reload()
                }
            }
            Button("Rename") {
                renaming = ProfileName(id: name)
            }
            Button("Duplicate") {
                do {
                    _ = try LayoutProfilesManager.store.duplicateProfile(name)
                } catch {
                    NSLog("layout profile: duplicate of \(name) failed: \(error)")
                }
                reload()
            }
            Button("Delete", role: .destructive) {
                if name == defaultName, profiles.count > 1 {
                    deletingDefault = ProfileName(id: name)
                } else {
                    deleting = ProfileName(id: name)
                }
            }
        }
    }

    private func delete(_ name: String, successor: String?) {
        do {
            try LayoutProfilesManager.deleteProfile(name)
            if let successor {
                LayoutProfilesManager.defaultProfileName = successor
            }
        } catch {
            NSLog("layout profile: delete of \(name) failed: \(error)")
        }
        reload()
    }
}

private struct ProfileName: Identifiable {
    let id: String
}

/// The default profile can hand its place to another one as it goes.
private struct DeleteDefaultProfileSheet: View {
    let profile: String
    let message: LocalizedStringResource
    let successors: [String]
    let onDelete: (_ successor: String?) -> Void

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        StandardSheet(
            title: "Delete \(profile)?", emblem: "trash", barAction: SheetBarAction("Cancel") { dismiss() }
        ) {
            SheetBodyText(message)
            SheetCard {
                ForEach(successors, id: \.self) { successor in
                    SheetRow(
                        icon: "star", label: "Delete and make \(successor) the default", role: .destructive
                    ) {
                        delete(successor: successor)
                    }
                    SheetRowSeparator(leadingColumn: 24)
                }
                SheetRow(icon: "star.slash", label: "Delete and clear default", role: .destructive) {
                    delete(successor: nil)
                }
            }
            // The first focus goes to the Cancel icon.
            .controllerFocusPriority(.destructive)
        }
    }

    private func delete(successor: String?) {
        onDelete(successor)
        dismiss()
    }
}

// MARK: - Canvas geometry

enum EditorCanvas {
    static func size(for orientation: ControlsOrientation) -> CGSize {
        let metrics = TouchZoneMetrics.reference
        let isLandscape = orientation == .landscape
        return CGSize(
            width: metrics.width(isLandscape: isLandscape),
            height: metrics.height(isLandscape: isLandscape))
    }

    /// The window safe area, not the zone insets of the metrics. The
    /// zone insets already hold the game height and the toolbar line,
    /// and a second copy of them empties the clamp band.
    static func safeArea(for orientation: ControlsOrientation) -> EdgeInsets {
        let insets = TouchZoneMetrics.referenceWindowInsets(isLandscape: orientation == .landscape)
        return EdgeInsets(
            top: insets.top, leading: insets.leading, bottom: insets.bottom,
            trailing: insets.trailing)
    }

    static func fakeGameRect(for orientation: ControlsOrientation) -> CGRect {
        let size = size(for: orientation)
        let top = orientation == .portrait ? safeArea(for: orientation).top : 0
        let game = GameAspect.fit(width: size.width, height: size.height - top)
        return CGRect(x: (size.width - game.width) / 2, y: top, width: game.width, height: game.height)
    }

    static func gameRect(in rect: CGRect) -> CGRect {
        let game = GameAspect.fit(width: rect.width, height: rect.height)
        return CGRect(
            x: rect.midX - game.width / 2, y: rect.midY - game.height / 2,
            width: game.width, height: game.height)
    }
}

// MARK: - Editor

/// The editor has its own `ControlsLayout`, because
/// `ControlsLayout.shared` can belong to a paused game.
struct LayoutProfileEditorView: View {
    let profileName: String

    @State private var currentName: String
    @State private var showRename = false
    @State private var diskScreen: ScreenRegionFile.ReadResult?
    @State private var layout: ControlsLayout
    @State private var actions = PlayerActionRegistry()
    @State private var editingOrientation: ControlsOrientation = .portrait
    @State private var editDialog: ControlsEditDialog?
    @State private var showSaveFailure = false
    @State private var savedOnLeave = false
    @Environment(\.dismiss) private var dismiss

    init(profileName: String, keys: [GameKey]) {
        self.profileName = profileName
        _currentName = State(initialValue: profileName)
        _layout = State(
            initialValue: ControlsLayout(
                editorForProfile: profileName, metrics: .reference, keys: keys))
    }

    private var canvas: ScreenCanvas {
        ScreenCanvas(
            size: EditorCanvas.size(for: editingOrientation),
            safeArea: EditorCanvas.safeArea(for: editingOrientation))
    }
    private var fakeGameRect: CGRect { EditorCanvas.fakeGameRect(for: editingOrientation) }

    private var screenPlacement: ScreenPlacement? {
        layout.effectiveScreenPlacement(
            stored: editingOrientation == .portrait ? diskScreen?.portrait : diskScreen?.landscape)
    }

    private var screenRegion: ScreenRegion? {
        screenPlacement.flatMap { canvas.region(for: $0, aspect: GameAspect.typical) }
    }

    private var screenRegionRect: CGRect? {
        screenRegion.map { canvas.rect(for: $0) }
    }

    private var placeholderGameRect: CGRect {
        screenRegionRect.map(EditorCanvas.gameRect(in:)) ?? fakeGameRect
    }

    var body: some View {
        VStack(spacing: Spacing.md) {
            EditorOrientationPicker(selection: $editingOrientation)
                .onChange(of: editingOrientation) { _, new in
                    try? layout.editorSave()
                    layout.setOrientation(new)
                    diskScreen = LayoutProfilesManager.store.readScreen(currentName)
                }

            EditorCanvasShell(
                layout: layout,
                actions: actions,
                orientation: editingOrientation,
                editMode: true,
                placeholderRect: placeholderGameRect,
                forcedOverlay: screenRegion?.overlay,
                editDialog: $editDialog
            ) { _, gameRect in
                screenGizmoLayers(gameRect: gameRect)
            }

            HStack(spacing: Spacing.xl) {
                Button("Add button") { editDialog = .sheet(.addButton) }
                Button {
                    layout.undoLastEdit()
                } label: {
                    Label("Undo", systemImage: "arrow.uturn.backward")
                }
                .disabled(!layout.canUndo)
                if editingOrientation == .portrait {
                    positionMenu
                }
            }
            .font(.footnote.weight(.semibold))
            .padding(.bottom, Spacing.md)
        }
        .navigationTitle(currentName)
        .navigationBarTitleDisplayMode(.inline)
        // Back saves first, so a failed save keeps the editor open.
        .navigationBarBackButtonHidden()
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Button("Back", systemImage: "chevron.backward", action: leave)
                    .tint(.primary)
            }
            ToolbarItem(placement: .primaryAction) {
                Button("Rename profile", systemImage: "pencil") {
                    showRename = true
                }
            }
        }
        .empoSheet(isPresented: $showRename) {
            RenameProfileSheet(profile: currentName) { newName in
                currentName = newName
                layout.editorRenamed(to: newName)
            }
        }
        .layoutSaveFailureDialog(isPresented: $showSaveFailure)
        .onAppear {
            layout.setOrientation(editingOrientation)
            layout.beginEditSession()
            diskScreen = LayoutProfilesManager.store.readScreen(currentName)
        }
        .onDisappear {
            layout.endEditSession()
            // A close of the whole sheet skips Back.
            if !savedOnLeave {
                try? layout.editorSave()
            }
        }
        .controlsEditDialogs(
            layout: layout,
            // The editor's registry has no game, so it reports fast
            // forward as off.
            actions: nil,
            dialog: $editDialog
        )
    }

    private func leave() {
        do {
            try layout.editorSave()
        } catch {
            showSaveFailure = true
            return
        }
        savedOnLeave = true
        dismiss()
    }

    private enum PositionChoice: Hashable {
        case automatic
        case preset(ScreenPreset)
        case custom
    }

    private var positionChoice: PositionChoice {
        switch screenPlacement {
        case nil: return .automatic
        case .preset(let preset): return .preset(preset)
        case .region: return .custom
        }
    }

    private var positionSelection: Binding<PositionChoice> {
        Binding(
            get: { positionChoice },
            set: { choice in
                withAnimation(ScreenRegionGizmo.moveAnimation) {
                    switch choice {
                    case .automatic:
                        layout.resetScreenEdit()
                    case .preset(let preset):
                        layout.recordScreenEdit(.preset(preset))
                    case .custom:
                        break
                    }
                }
            })
    }

    private var positionMenu: some View {
        EmpoPicker(
            "Screen position", selection: positionSelection,
            options: [.automatic, .preset(.top), .preset(.topCenter), .preset(.center)]
                + (positionChoice == .custom ? [.custom] : [])
        ) { choice in
            switch choice {
            case .automatic: Text("Automatic")
            case .preset(.top): Text("Top")
            case .preset(.topCenter): Text("Top-center")
            case .preset(.center): Text("Center")
            case .custom: Text("Custom")
            }
        } menuLabel: {
            HStack(spacing: Spacing.xs) {
                Text("Screen position")
                Image(systemName: "chevron.up.chevron.down")
                    .font(.caption2)
            }
        }
    }

    /// These layers must stay below the controls overlay. Above it,
    /// the move surface takes drags from controls inside the region.
    @ViewBuilder
    private func screenGizmoLayers(gameRect: CGRect) -> some View {
        ScreenRegionGizmo(
            canvas: canvas,
            allowedRect: layout.screenDragAllowedRect(
                in: canvas, overlayOn: screenRegion?.overlay ?? false),
            baseRect: screenRegionRect ?? gameRect,
            onDragBegan: {
                layout.beginScreenDrag(
                    autoReference: screenPlacement == nil
                        ? canvas.region(for: fakeGameRect)
                        : nil)
            },
            onDragChanged: { region in
                layout.screenDragChanged(region)
            },
            onDragEnded: { region in
                layout.endScreenDrag(region: region)
            },
            // The flag must ride through editor drags too, or a
            // one-point nudge in the editor silently strips
            // "overlay": true from the profile.
            overlayOn: screenRegion?.overlay ?? false
        )

        ScreenRegionChips(
            rect: screenRegionRect ?? gameRect,
            showsReset: screenPlacement != nil,
            onReset: {
                // The mock canvas has no engine: the SwiftUI
                // animation on the placeholder IS the reset
                // animation.
                withAnimation(ScreenRegionGizmo.moveAnimation) {
                    layout.resetScreenEdit()
                }
            }
        )
    }
}

// MARK: - Shared canvas shell

struct EditorCanvasShell<UnderControls: View>: View {
    var layout: ControlsLayout
    var actions: PlayerActionRegistry
    let orientation: ControlsOrientation
    let editMode: Bool
    var placeholderRect: CGRect?
    var forcedOverlay: Bool?
    var editDialog: Binding<ControlsEditDialog?> = .constant(nil)
    var hitTesting = true
    @ViewBuilder let underControls: (CGSize, CGRect) -> UnderControls

    var body: some View {
        GeometryReader { outer in
            let size = EditorCanvas.size(for: orientation)
            let scale = min(
                outer.size.width / size.width, outer.size.height / size.height)
            canvas(size: size)
                .frame(width: size.width, height: size.height)
                .scaleEffect(scale)
                .frame(width: size.width * scale, height: size.height * scale)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private func canvas(size: CGSize) -> some View {
        let safeArea = EditorCanvas.safeArea(for: orientation)
        let gameRect = placeholderRect ?? EditorCanvas.fakeGameRect(for: orientation)
        let controlsMinY = ControlsZone.toolbarBottomY(
            isPortrait: orientation == .portrait,
            gameRect: gameRect,
            safeArea: safeArea,
            btnSize: IconButtonSize.sm.points,
            geoHeight: size.height,
            forcedOverlay: forcedOverlay)

        return ZStack {
            RoundedRectangle(cornerRadius: Radius.sm)
                .fill(Color.black)

            Rectangle()
                .fill(Color.white.opacity(0.08))
                .overlay(
                    Text("Game screen")
                        .font(.headline)
                        .foregroundStyle(.white.opacity(0.3))
                )
                .frame(width: gameRect.width, height: gameRect.height)
                .position(x: gameRect.midX, y: gameRect.midY)

            underControls(size, gameRect)

            GeometryReader { geo in
                PlayerControlsOverlay(
                    layout: layout,
                    actions: actions,
                    geo: geo,
                    controlsMinY: controlsMinY,
                    editMode: editMode,
                    safeArea: safeArea,
                    isPreview: true,
                    editDialog: editDialog,
                    keys: EngineSessionCoordinator.shared.heldKeys
                )
            }
            .allowsHitTesting(hitTesting)
        }
        .clipShape(RoundedRectangle(cornerRadius: Radius.sm))
    }
}

struct EditorOrientationPicker: View {
    @Binding var selection: ControlsOrientation

    var body: some View {
        EmpoSegmentedPicker("Orientation", selection: $selection, options: [.portrait, .landscape]) {
            $0 == .landscape ? Text("Landscape") : Text("Portrait")
        }
        .padding(.horizontal, Spacing.xl)
    }
}

// MARK: - Names

private struct NewProfileSheet: View {
    let onCreate: () -> Void
    @Environment(\.controlsLayout) private var playerLayout

    var body: some View {
        ProfileNameSheet(
            title: "New profile", message: "A new profile starts from the Empo default layout.",
            action: "Create",
            name: LayoutProfilesManager.store.uniqueName(
                base: String(localized: "My layout", comment: "Name of a new layout profile."))
        ) { name in
            try LayoutProfilesManager.createProfileFromBuiltins(rawName: name, keys: playerLayout.gameKeys)
            onCreate()
        }
    }
}

private struct RenameProfileSheet: View {
    let profile: String
    let onRename: (_ newName: String) -> Void

    var body: some View {
        ProfileNameSheet(title: "Rename profile", action: "Rename", name: profile) { name in
            guard let newName = try LayoutProfilesManager.renameProfile(profile, toRawName: name) else {
                return
            }
            onRename(newName)
        }
    }
}

/// Stays open with the reason when `save` throws, so the user can try
/// another name.
private struct ProfileNameSheet: View {
    let title: LocalizedStringResource
    var message: LocalizedStringResource?
    let action: LocalizedStringResource
    @State var name: String
    let save: (String) throws -> Void

    @Environment(\.dismiss) private var dismiss
    @FocusState private var isTyping: Bool
    @State private var failure: LocalizedStringResource?

    var body: some View {
        StandardSheet(title: title, barAction: SheetBarAction("Cancel") { dismiss() }) {
            if let message { SheetBodyText(message) }
            SheetCard {
                TextField("Name", text: $name)
                    .focused($isTyping)
                    .submitLabel(.done)
                    .onSubmit(submit)
                    .padding(Spacing.lg)
                    .controllerKeyboard("Name", text: $name, kind: .name)
            }
            if let failure {
                Label(failure, systemImage: "exclamationmark.triangle.fill")
                    .font(.footnote)
                    .foregroundStyle(.red)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        } footer: {
            SheetPrimaryButton(action, action: submit)
        }
        .onAppear { isTyping = !ControllerFocus.shared.isActive }
        .onChange(of: name) { failure = nil }
    }

    private func submit() {
        do {
            try save(name)
            dismiss()
        } catch {
            NSLog("layout profile: \(name) was not saved: \(error)")
            let reason: LocalizedStringResource =
                error is LayoutProfileStore.StoreError
                ? "That name is taken or uses characters Empo can't save. Try letters, numbers and spaces."
                : "Couldn't save your layout. Free up some space and try again."
            failure = reason
            UIAccessibility.post(notification: .announcement, argument: String(localized: reason))
        }
    }
}

extension View {
    func layoutSaveFailureDialog(isPresented: Binding<Bool>) -> some View {
        empoDialog(isPresented: isPresented) {
            EmpoDialog(
                "Couldn't save your layout", emblem: "exclamationmark.triangle",
                message: Text("Free up some space and try again.")
            ) {
                Button("Got it") {}
            }
        }
    }
}

// MARK: - Built-in viewer

struct BuiltinLayoutViewerView: View {
    @State private var layout: ControlsLayout
    @State private var actions = PlayerActionRegistry()
    @State private var orientation: ControlsOrientation = .portrait
    @State private var showCreateSheet = false

    init(keys: [GameKey]) {
        _layout = State(initialValue: ControlsLayout(viewerForBuiltins: .reference, keys: keys))
    }

    var body: some View {
        VStack(spacing: Spacing.md) {
            EditorOrientationPicker(selection: $orientation)
                .onChange(of: orientation) { _, new in
                    layout.setOrientation(new)
                }

            EditorCanvasShell(
                layout: layout,
                actions: actions,
                orientation: orientation,
                editMode: false,
                hitTesting: false
            ) { _, _ in
                EmptyView()
            }

            VStack(alignment: .leading, spacing: Spacing.sm) {
                Text("Empo comes with this layout. Games use it when nothing else applies.")
                Text(
                    "This layout is read-only. To make your own, duplicate it and edit the copy."
                )
            }
            .font(.footnote)
            .foregroundStyle(.secondary)
            .padding(.horizontal, Spacing.xl)

            Button("Duplicate as profile") {
                showCreateSheet = true
            }
            .font(.footnote.weight(.semibold))
            .padding(.bottom, Spacing.md)
        }
        .navigationTitle("Empo default")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            layout.setOrientation(orientation)
        }
        .empoSheet(isPresented: $showCreateSheet) { NewProfileSheet(onCreate: {}) }
    }
}
