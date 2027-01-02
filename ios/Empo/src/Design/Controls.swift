// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Mateo M. Additional terms apply: see ADDITIONAL-TERMS.md.

import SwiftUI

// The system controls that a controller can't use, each with the
// same look and a way in for the controller. SwiftLint points here.

/// A picker that shows its options in a menu or on a page. A opens them
/// in a sheet. With a `menuLabel`, the picker is a menu under that label.
struct EmpoPicker<Value: Hashable, MenuLabel: View>: View {
    let title: LocalizedStringResource
    @Binding var selection: Value
    let options: [Value]
    let label: (Value) -> Text
    let menuLabel: MenuLabel?

    init(
        _ title: LocalizedStringResource, selection: Binding<Value>, options: [Value],
        label: @escaping (Value) -> Text, @ViewBuilder menuLabel: () -> MenuLabel
    ) {
        self.title = title
        _selection = selection
        self.options = options
        self.label = label
        self.menuLabel = menuLabel()
    }

    var body: some View {
        control.controllerFocusMenu(String(localized: title)) {
            ForEach(options, id: \.self) { option in
                ControllerMenuOption(isSelected: option == selection) {
                    selection = option
                } label: {
                    label(option)
                }
            }
        }
    }

    @ViewBuilder private var control: some View {
        if let menuLabel {
            Menu {
                picker
            } label: {
                menuLabel
            }
        } else {
            picker
        }
    }

    private var picker: some View {
        Picker(selection: $selection) {
            ForEach(options, id: \.self) { label($0).tag($0) }
        } label: {
            Text(title)
        }
    }
}

extension EmpoPicker where MenuLabel == Never {
    init(
        _ title: LocalizedStringResource, selection: Binding<Value>, options: [Value],
        label: @escaping (Value) -> Text
    ) {
        self.title = title
        _selection = selection
        self.options = options
        self.label = label
        menuLabel = nil
    }
}

#if os(iOS)
/// Left and right change the choice while the picker has the focus, and A
/// goes to the next one.
struct EmpoSegmentedPicker<Value: Hashable>: View {
    let title: LocalizedStringResource
    @Binding var selection: Value
    let options: [Value]
    let label: (Value) -> Text

    init(
        _ title: LocalizedStringResource, selection: Binding<Value>, options: [Value],
        label: @escaping (Value) -> Text
    ) {
        self.title = title
        _selection = selection
        self.options = options
        self.label = label
    }

    var body: some View {
        Picker(selection: $selection) {
            ForEach(options, id: \.self) { label($0).tag($0) }
        } label: {
            Text(title)
        }
        .pickerStyle(.segmented)
        .controllerFocusAdjustable($selection, options: options)
    }
}
#endif

/// Left and right change the value while the slider has the focus.
struct EmpoSlider: View {
    @Binding var value: Double
    let range: ClosedRange<Double>
    let step: Double?
    let onEditingChanged: (Bool) -> Void

    init(
        value: Binding<Double>, in range: ClosedRange<Double> = 0...1, step: Double? = nil,
        onEditingChanged: @escaping (Bool) -> Void = { _ in }
    ) {
        _value = value
        self.range = range
        self.step = step
        self.onEditingChanged = onEditingChanged
    }

    var body: some View {
        slider.controllerFocusAdjustable(
            $value, in: range, step: step ?? (range.upperBound - range.lowerBound) / 20,
            onEditingChanged: onEditingChanged)
    }

    @ViewBuilder private var slider: some View {
        if let step {
            Slider(value: $value, in: range, step: step, onEditingChanged: onEditingChanged)
        } else {
            Slider(value: $value, in: range, onEditingChanged: onEditingChanged)
        }
    }
}

/// A navigation link that is a row of a `List` or a `Form`.
struct EmpoNavigationLink<Label: View, Destination: View>: View {
    @ViewBuilder let destination: () -> Destination
    @ViewBuilder let label: () -> Label
    #if os(macOS)
    @State private var isOpen = false

    /// B goes back from a page because the page is a scope.
    private var page: some View { PresentedScope(content: destination()) }
    #endif

    var body: some View {
        #if os(iOS)
        NavigationLink(destination: destination) {
            label()
                .frame(maxWidth: .infinity, alignment: .leading)
                .controllerFocusListRow()
        }
        #else
        NavigationLink {
            page
        } label: {
            label()
                .frame(maxWidth: .infinity, alignment: .leading)
                .controllerFocusable { isOpen = true }
        }
        .navigationDestination(isPresented: $isOpen) { page }
        #endif
    }
}

extension EmpoNavigationLink where Label == Text {
    init(_ title: LocalizedStringResource, @ViewBuilder destination: @escaping () -> Destination) {
        self.init(destination: destination) { Text(title) }
    }
}

/// A row that opens and closes. A does both when the label is a title. A
/// label that is a control keeps A, and Y opens and closes the row.
struct EmpoDisclosureGroup<Label: View, Content: View>: View {
    @ViewBuilder let content: () -> Content
    @ViewBuilder let label: (_ toggle: @escaping () -> Void) -> Label
    @State private var isExpanded = false

    var body: some View {
        DisclosureGroup(isExpanded: $isExpanded, content: content) {
            label { withAnimation { isExpanded.toggle() } }
        }
    }
}

extension EmpoDisclosureGroup where Label == EmpoDisclosureTitle {
    init(_ title: LocalizedStringResource, @ViewBuilder content: @escaping () -> Content) {
        self.init(content: content) { EmpoDisclosureTitle(title: Text(title), toggle: $0) }
    }

    @_disfavoredOverload
    init(_ title: String, @ViewBuilder content: @escaping () -> Content) {
        self.init(content: content) { EmpoDisclosureTitle(title: Text(title), toggle: $0) }
    }
}

struct EmpoDisclosureTitle: View {
    let title: Text
    let toggle: () -> Void
    #if os(macOS)
    private let arrowWidth = Spacing.lg
    #endif

    var body: some View {
        #if os(iOS)
        title
            .frame(maxWidth: .infinity, alignment: .leading)
            .controllerFocusable(action: toggle)
            // A wider ring touches the arrow beside the title.
            .controllerFocusRingTight()
        #else
        // The ring goes around the arrow too.
        title
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.leading, arrowWidth)
            .controllerFocusable(action: toggle)
            .padding(.leading, -arrowWidth)
        #endif
    }
}

extension View {
    /// A context menu whose items Y shows in a sheet. `isEnabled` is
    /// false when `items` is empty.
    func empoContextMenu<Items: View>(
        _ title: String, isEnabled: Bool = true, @ViewBuilder items: @escaping () -> Items
    ) -> some View {
        contextMenu(menuItems: items)
            .controllerFocusMoreMenu(title, isEnabled: isEnabled, items: items)
    }
}

extension View {
    /// Opens a list at its selected row, and again when its rows load. Only
    /// a row near the screen exists, so a controller could not start on one
    /// that is further down.
    func scrollsToSelection<Row: Hashable>(_ row: Row?, rowCount: Int) -> some View {
        ScrollViewReader { proxy in
            onChange(of: rowCount, initial: true) {
                // An optional is never equal to the ID of a row.
                if let row { proxy.scrollTo(row, anchor: .center) }
            }
        }
    }
}
