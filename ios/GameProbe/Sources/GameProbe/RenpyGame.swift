// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Mateo M. Additional terms apply: see ADDITIONAL-TERMS.md.

import Foundation

/// Tells whether a Ren'Py core can run a folder, and which one.
///
/// A release of a Ren'Py game has the game in `game/` and a copy of the
/// engine in `renpy/`. The core runs `game/` with its own engine. A
/// release for the Mac has both folders in
/// `<Game>.app/Contents/Resources/autorun`.
public enum RenpyGame {

    public static func isGameRoot(_ url: URL, fileManager: FileManager = .default) -> Bool {
        var isDirectory: ObjCBool = false
        return ["py", "pyo", "pyc"].contains {
            fileManager.fileExists(atPath: url.appendingPathComponent("renpy/__init__.\($0)").path)
        }
            && fileManager.fileExists(
                atPath: url.appendingPathComponent("game").path, isDirectory: &isDirectory)
            && isDirectory.boolValue
    }

    /// Ren'Py 7 and older run on Python 2. Each release has the version
    /// that made it, such as `(7, 4, 11)`, in `game/script_version.txt`.
    /// A developer can leave that file out. Then the engine tells, because
    /// only Python 2 compiles to `.pyo`. An update can leave both of an old
    /// release, but only Python 3 makes `__pycache__`.
    public static func usesPython2(_ url: URL, fileManager: FileManager = .default) -> Bool {
        if fileManager.fileExists(atPath: url.appendingPathComponent("renpy/__pycache__").path) {
            return false
        }
        if let text = try? String(
            contentsOf: url.appendingPathComponent("game/script_version.txt"), encoding: .utf8),
            let major = Int(text.drop { !$0.isNumber }.prefix { $0.isNumber })
        {
            return major < 8
        }
        return fileManager.fileExists(atPath: url.appendingPathComponent("renpy/__init__.pyo").path)
    }

    /// The title from `game/options.rpy`. Most releases have only the
    /// compiled file, so then it is the name of the program, which
    /// Ren'Py gives to a `.py`, a `.sh` and an `.exe` file.
    public static func title(at url: URL, fileManager: FileManager = .default) -> String? {
        if let options = try? String(
            contentsOf: url.appendingPathComponent("game/options.rpy"), encoding: .utf8),
            let title = title(inOptions: options)
        {
            return title
        }
        let names = ((try? fileManager.contentsOfDirectory(atPath: url.path)) ?? []).sorted()
        for suffix in [".py", ".sh", "-32.exe", ".exe"] {
            let programs = names.filter { $0.hasSuffix(suffix) }.map { String($0.dropLast(suffix.count)) }
            // The programs of the engine itself.
            if let name = programs.first(where: { !["renpy", "renpy-32"].contains($0) }) {
                return name
            }
        }
        return nil
    }

    /// Reads `define config.name = _("The Question")`. Old projects
    /// have no `define` and no `_()`, and can have `u"The Question"`.
    static func title(inOptions options: String) -> String? {
        let name = #""((?:[^"\\\n]|\\.)+)"|'((?:[^'\\\n]|\\.)+)'"#
        let pattern = #"(?m)^\s*(?:define\s+)?config\.name\s*=\s*(?:_\(\s*)?[uU]?(?:"# + name + ")"
        guard
            let regex = try? NSRegularExpression(pattern: pattern),
            let match = regex.firstMatch(in: options, range: NSRange(options.startIndex..., in: options)),
            let range = Range(match.range(at: 1), in: options) ?? Range(match.range(at: 2), in: options)
        else { return nil }
        let title = decodeEscapes(options[range]).trimmingCharacters(in: .whitespaces)
        return title.isEmpty ? nil : title
    }

    /// Decodes the escapes of a Python string. The title becomes the name
    /// of a folder, so a line break or a tab becomes a space.
    private static func decodeEscapes(_ text: Substring) -> String {
        var title = ""
        var rest = text
        while let character = rest.popFirst() {
            guard character == "\\", let escape = rest.popFirst() else {
                title.append(character)
                continue
            }
            switch escape {
            case "n", "r", "t":
                title.append(" ")
            case "x", "u", "U":
                let digits = rest.prefix(escape == "x" ? 2 : escape == "u" ? 4 : 8)
                rest = rest.dropFirst(digits.count)
                if let scalar = UInt32(digits, radix: 16).flatMap(Unicode.Scalar.init), scalar.value >= 32 {
                    title.unicodeScalars.append(scalar)
                }
            case "\\", "\"", "'":
                title.append(escape)
            default:
                title.append("\\")
                title.append(escape)
            }
        }
        return title
    }

    /// The picture behind the main menu, or the icon of the window. A
    /// game that keeps them in an `.rpa` archive has no file to show.
    public static func titlePicture(at url: URL, fileManager: FileManager = .default) -> URL? {
        ["main_menu.png", "window_icon.png"]
            .map { url.appendingPathComponent("game/gui/\($0)") }
            .first { fileManager.fileExists(atPath: $0.path) }
    }
}
