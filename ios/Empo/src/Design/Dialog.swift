// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Mateo M. Additional terms apply: see ADDITIONAL-TERMS.md.

import SwiftUI

/// A question, a warning or a notice, with one line of why and its
/// answers. The rules live in the Dialogs section of
/// `ios/Empo/docs/design-system.md`.
///
/// ```swift
/// .empoDialog(item: $gameToDelete) { game in
///     EmpoDialog("Delete this game?", emblem: "trash", message: Text("Its saves stay.")) {
///         Button("Cancel", role: .cancel) {}
///         Button("Delete", role: .destructive) { delete(game) }
///     }
/// }
/// ```
///
/// Cancel, B and a swipe down all clear the binding and run nothing
/// else, so work that a cancel must do goes in the binding's setter.
///
/// A dialog waits until the sheet over its screen closes. Set
/// `replacesSheet` only when something waits for the answer.
struct EmpoDialog<Answers: View> {
    let title: LocalizedStringResource
    let emblem: String
    let message: Text?
    let answers: Answers

    init(
        _ title: LocalizedStringResource, emblem: String, message: Text? = nil,
        @ViewBuilder answers: () -> Answers
    ) {
        self.title = title
        self.emblem = emblem
        self.message = message
        self.answers = answers()
    }

    /// For text built at runtime, which has no translation key.
    @_disfavoredOverload
    init(
        _ title: String, emblem: String, message: Text? = nil,
        @ViewBuilder answers: () -> Answers
    ) {
        self.init(
            LocalizedStringResource(verbatim: title), emblem: emblem, message: message, answers: answers)
    }
}

extension LocalizedStringResource {
    /// For a name, such as of a game called "More", which a lookup in the
    /// translations would change.
    init(verbatim text: String) {
        // Xcode would add the literal "\(text)" to the string catalog.
        var value = String.LocalizationValue.StringInterpolation(literalCapacity: 0, interpolationCount: 1)
        value.appendInterpolation(text)
        self.init(String.LocalizationValue(stringInterpolation: value))
    }
}

extension View {
    func empoDialog<Item: Identifiable, Answers: View>(
        item: Binding<Item?>, replacesSheet: Bool = false,
        content: @escaping (Item) -> EmpoDialog<Answers>
    ) -> some View {
        modifier(DialogPresenter(item: item, replacesSheet: replacesSheet, dialog: content))
    }

    func empoDialog<Answers: View>(
        isPresented: Binding<Bool>, content: @escaping () -> EmpoDialog<Answers>
    ) -> some View {
        empoDialog(
            item: Binding(
                get: { isPresented.wrappedValue ? OpenDialog() : nil },
                set: { if $0 == nil { isPresented.wrappedValue = false } })
        ) { _ in content() }
    }
}

/// The item of a dialog that opens from a `Bool`.
private struct OpenDialog: Identifiable {
    let id = 0
}

/// An answer runs once the dialog is gone, because it may open a sheet
/// or push a page. The binding keeps its item until then, so the text
/// never changes while the dialog closes.
private struct DialogPresenter<Item: Identifiable, Answers: View>: ViewModifier {
    @Binding var item: Item?
    let replacesSheet: Bool
    let dialog: (Item) -> EmpoDialog<Answers>
    @State private var closingID: Item.ID?
    @State private var answer: (() -> Void)?
    @State private var isOpen = false
    @Environment(\.controllerFocusScope) private var scope

    func body(content: Content) -> some View {
        content.onChange(of: item?.id) { _, id in
            if replacesSheet, id != nil, !isOpen { ControllerFocus.shared.closeSheet(over: scope) }
        }
        .empoSheet(
            item: Binding(
                get: { item?.id == closingID ? nil : item },
                set: { if $0 == nil { closingID = item?.id } }),
            onDismiss: finish
        ) { item in
            DialogSheet(dialog: dialog(item)) { answer in
                guard closingID == nil else { return }
                self.answer = answer
                closingID = item.id
            }
            .onAppear { isOpen = true }
        }
    }

    private func finish() {
        let answer = answer
        let closedID = closingID
        self.answer = nil
        closingID = nil
        isOpen = false
        answer?()
        // The answer can already have brought up the next item.
        if let closedID, item?.id == closedID { item = nil }
    }
}

struct DialogSheet<Answers: View>: View {
    let dialog: EmpoDialog<Answers>
    let choose: (@escaping () -> Void) -> Void

    var body: some View {
        StandardSheet(
            title: dialog.title, emblem: dialog.emblem, surface: surface
        ) {
            if let message = dialog.message { SheetBodyText(message) }
        } footer: {
            DialogAnswersLayout { dialog.answers }
                .buttonStyle(DialogAnswerStyle(choose: choose))
        }
        .backgroundPreferenceValue(DialogKeys.self, keys)
    }

    /// Return takes the action, Esc takes Cancel. A notice has one answer,
    /// and both keys take it. Without a Cancel, Esc closes the question
    /// unanswered, as B does.
    private func keys(_ answers: DialogKeys.Answers) -> some View {
        Group {
            if let action = answers.action {
                Button("", action: action).keyboardShortcut(.defaultAction)
            }
            if let escape = answers.cancel ?? (answers.isQuestion ? { choose {} } : answers.action) {
                Button("", action: escape).keyboardShortcut(.cancelAction)
            }
        }
        .buttonStyle(.plain)
        .hidden()
    }

    private var surface: SheetSurface {
        #if os(iOS)
        AppState.shared.phase == .playing ? .material : .grouped
        #else
        .grouped
        #endif
    }
}

/// The answers of the keyboard keys. SwiftUI ignores a shortcut that a
/// button style sets, so each answer hands its action to the dialog.
private struct DialogKeys: PreferenceKey {
    struct Answers {
        var cancel: (@MainActor () -> Void)?
        var action: (@MainActor () -> Void)?
        var isQuestion = false
    }

    static let defaultValue = Answers()

    static func reduce(value: inout Answers, nextValue: () -> Answers) {
        let next = nextValue()
        value.cancel = value.cancel ?? next.cancel
        value.action = value.action ?? next.action
        value.isQuestion = value.isQuestion || next.isQuestion
    }
}

/// Cancel and the action side by side in equal widths. Three answers, or
/// text too long for half the width, stack with the action on top.
private struct DialogAnswersLayout: Layout {
    private static let spacing = Spacing.md

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout Void) -> CGSize {
        let width = proposal.width ?? rowWidth(of: subviews)
        let heights = heights(of: subviews, in: width)
        let height =
            fitsRow(subviews, in: width)
            ? heights.max() ?? 0
            : heights.reduce(0, +) + Self.spacing * CGFloat(max(subviews.count - 1, 0))
        return CGSize(width: width, height: height)
    }

    func placeSubviews(
        in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout Void
    ) {
        let heights = heights(of: subviews, in: bounds.width)
        if fitsRow(subviews, in: bounds.width) {
            let width = answerWidth(of: subviews, in: bounds.width)
            for (index, subview) in subviews.enumerated() {
                subview.place(
                    at: CGPoint(
                        x: bounds.minX + CGFloat(index) * (width + Self.spacing), y: bounds.minY),
                    proposal: ProposedViewSize(width: width, height: bounds.height))
            }
            return
        }
        var y = bounds.minY
        for (subview, height) in zip(subviews, heights).reversed() {
            subview.place(
                at: CGPoint(x: bounds.minX, y: y),
                proposal: ProposedViewSize(width: bounds.width, height: height))
            y += height + Self.spacing
        }
    }

    private func rowWidth(of subviews: Subviews) -> CGFloat {
        let widest = subviews.map { $0.sizeThatFits(.unspecified).width }.max() ?? 0
        return widest * CGFloat(subviews.count) + Self.spacing * CGFloat(max(subviews.count - 1, 0))
    }

    private func fitsRow(_ subviews: Subviews, in width: CGFloat) -> Bool {
        subviews.count <= 2 && rowWidth(of: subviews) <= width
    }

    private func answerWidth(of subviews: Subviews, in width: CGFloat) -> CGFloat {
        guard fitsRow(subviews, in: width), subviews.count == 2 else { return width }
        return (width - Self.spacing) / 2
    }

    private func heights(of subviews: Subviews, in width: CGFloat) -> [CGFloat] {
        let width = answerWidth(of: subviews, in: width)
        return subviews.map { $0.sizeThatFits(ProposedViewSize(width: width, height: nil)).height }
    }
}

/// The role sets the look and the first focus of an answer. A stray A
/// then cancels a destructive dialog and accepts a safe one. A stray
/// Return accepts a safe one and does nothing in a destructive one.
private struct DialogAnswerStyle: PrimitiveButtonStyle {
    let choose: (@escaping () -> Void) -> Void

    func makeBody(configuration: Configuration) -> some View {
        DialogAnswer(configuration: configuration, choose: choose)
    }
}

private struct DialogAnswer: View {
    let configuration: PrimitiveButtonStyleConfiguration
    let choose: (@escaping () -> Void) -> Void
    @Environment(\.isSecondDialogAnswer) private var isSecond

    var body: some View {
        switch configuration.role {
        case .cancel?:
            button
                .buttonStyle(.secondary)
                .preference(key: DialogKeys.self, value: .init(cancel: press))
        case .destructive?:
            button
                .buttonStyle(.primary(tint: .destructive))
                .controllerFocusPriority(.destructive)
                .preference(key: DialogKeys.self, value: .init(isQuestion: true))
        default:
            if isSecond {
                button
                    .buttonStyle(.secondary)
                    .preference(key: DialogKeys.self, value: .init(isQuestion: true))
            } else {
                button
                    .buttonStyle(.primary)
                    .controllerFocusPriority(.first)
                    .preference(key: DialogKeys.self, value: .init(action: press))
            }
        }
    }

    private var button: some View {
        Button(role: configuration.role, action: press) {
            configuration.label.frame(maxWidth: .infinity)
        }
    }

    private func press() {
        if configuration.role == .destructive { Haptics.impact() }
        choose(configuration.trigger)
    }
}

extension EnvironmentValues {
    @Entry fileprivate var isSecondDialogAnswer = false
}

extension View {
    /// For the weaker of two answers that both go ahead. A dialog has one
    /// primary answer.
    func secondDialogAnswer() -> some View {
        environment(\.isSecondDialogAnswer, true)
    }
}
