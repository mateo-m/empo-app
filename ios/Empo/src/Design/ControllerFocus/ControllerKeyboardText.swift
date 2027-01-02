// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Mateo M. Additional terms apply: see ADDITIONAL-TERMS.md.

/// What a controller button does while the controller keyboard is open.
enum ControllerKeyboardShortcut {
    case delete, space, caretLeft, caretRight, shift, symbols, done
}

extension ControllerCommand {
    /// Y types a space on the keyboard, where no key has more actions.
    var shortcut: ControllerKeyboardShortcut? {
        switch self {
        case .type(let shortcut): shortcut
        case .more: .space
        case .move, .activate, .back: nil
        }
    }
}

enum ControllerKeyboardKind {
    case text
    /// Starts with a capital letter.
    case name
    /// Has a key for `https://`.
    case address
    /// Hides the text until the user shows it.
    case secret
}

/// The text of the controller keyboard, its caret, and which characters
/// the keys type.
struct ControllerKeyboardText {
    enum Shift { case off, once, locked }

    private(set) var characters: [Character]
    /// How many characters are before the caret.
    private(set) var caret: Int
    private(set) var shift: Shift
    private(set) var showsSymbols = false

    init(_ text: String, kind: ControllerKeyboardKind) {
        characters = Array(text)
        caret = characters.count
        shift = kind == .name && text.isEmpty ? .once : .off
    }

    var text: String { String(characters) }

    /// The character keys, top to bottom.
    var rows: [[String]] {
        let rows =
            showsSymbols
            ? ["1234567890", "-/:;()$&@\"", ".,?!'_#%+=", "*^~|\\<>[]{}`"]
            : ["1234567890", "qwertyuiop", "asdfghjkl", "zxcvbnm,."]
        return rows.map { row in row.map { shift == .off ? String($0) : $0.uppercased() } }
    }

    mutating func insert(_ key: String) {
        characters.insert(contentsOf: key, at: caret)
        caret += key.count
        if shift == .once, key.contains(where: \.isLetter) { shift = .off }
    }

    mutating func perform(_ shortcut: ControllerKeyboardShortcut) {
        switch shortcut {
        case .delete:
            guard caret > 0 else { return }
            caret -= 1
            characters.remove(at: caret)
        case .space: insert(" ")
        case .caretLeft: caret = max(caret - 1, 0)
        case .caretRight: caret = min(caret + 1, characters.count)
        case .shift:
            showsSymbols = false
            shift =
                switch shift {
                case .off: .once
                case .once: .locked
                case .locked: .off
                }
        case .symbols: showsSymbols.toggle()
        case .done: break
        }
    }
}
