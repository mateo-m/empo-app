// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Mateo M. Additional terms apply: see ADDITIONAL-TERMS.md.

import Foundation

/// Combined analysis of a game's script sources and runtime
/// markers. It replaces the parallel `RubyVersionDetection` and
/// `GameSettings.detectModernRubyScripts` sniffers. Ruby dispatch
/// and the syntax-transform mode now come from one profile result.
public enum GameScriptProfile {

    /// Schema version for the detection results stored on
    /// `GameMetadata`. If the heuristics change enough to
    /// re-classify imported games, bump this version.
    public enum Schema: String, Sendable {
        case initial = "initial"
        case bundledRubyDLL = "bundled-ruby-dll"
        case noStandaloneFramework = "no-standalone-framework"
        case dropRuby30 = "drop-ruby-30"
        case tightenGrammarSniff = "tighten-grammar-sniff"
        /// Unified profile module: one sniff drives the ruby version
        /// and the modern-script classification.
        case unified = "unified"
        /// Read script grammar outranks bundled-runtime packaging
        /// when the sniffer reached the source.
        case sourceOverPackaging = "source-over-packaging"
        /// RGSS2 games run on Ruby 1.8, and the endless-def token
        /// skips the RGSS2/3 `def` stat method.
        case rgss2Ruby18 = "rgss2-ruby18"
        /// Legacy scripts that call Ruby 1.9+ methods run on Ruby
        /// 3.1 with the legacy transform, not on Ruby 1.8.
        case mixedRuby31 = "mixed-ruby31"
        /// Modern grammar tokens count only in code, not in comments,
        /// strings, or heredocs, except inside `#{...}`.
        case codeOnlyTokens = "code-only-tokens"
        /// A `<<` right after a value, or with no end line after it, is
        /// a shift, not a heredoc that hides the rest of the scripts
        /// from the Ruby 1.9 check.
        case shiftNotHeredoc = "shift-not-heredoc"
        /// The scan also reads the Pokemon Essentials plugin code in
        /// `Data/PluginScripts.rxdata`.
        case pluginScripts = "plugin-scripts"
        /// Modern grammar outranks a bundled Ruby 1.8 or 1.9 DLL, and
        /// only a Ruby 3.1 game has a syntax transform.
        case oneRubyChoice = "one-ruby-choice"
        /// The scan also reads the scripts that `mkxp.json` names, and a
        /// block parameter default reads as Ruby 1.9 grammar.
        case configScripts = "config-scripts"
        /// A 1.9 call under Zeus81's `vxace?` check, or in a `case` or
        /// `begin` block whose `end` line has a 1.9 check, does not count.
        case vxAceGuard = "vx-ace-guard"
        /// A keyword parameter in a `def` reads as modern grammar, and
        /// the scan reads up to 16 MB of loose scripts.
        case keywordParameter = "keyword-parameter"
        /// A `prepend` call reads as a Ruby 1.9+ call.
        case prependCall = "prepend-call"
        /// The scan also reads the Scripts file inside an encrypted
        /// `.rgssad`, `.rgss2a`, or `.rgss3a` archive.
        case archivedScripts = "archived-scripts"
        /// A keyword parameter after a nested default or a line break
        /// reads as modern grammar.
        case multilineKeywordParameter = "multiline-keyword-parameter"
        /// One squiggly heredoc, `%i` symbol array, or endless range
        /// reads as modern grammar.
        case ruby2Syntax = "ruby2-syntax"
    }

    public static let currentSchema: Schema = .ruby2Syntax

    /// The Ruby that runs the game. Only Ruby 3.1 has the syntax
    /// transform, so only Ruby 3.1 has a legacy or modern mode.
    public enum Ruby: Codable, Equatable, Sendable {
        case ruby18
        case ruby19
        case ruby31(convertLegacy: Bool)

        /// 18, 19 or 31.
        public var code: Int {
            switch self {
            case .ruby18: 18
            case .ruby19: 19
            case .ruby31: 31
            }
        }

        public var modernScripts: Bool { self == .ruby31(convertLegacy: false) }
    }

    public struct Result {
        public let ruby: Ruby
        public let grammar: RubyScriptGrammarSniffer.Result
    }

    /// Analyzes `gameDirectory` once and returns Ruby dispatch and
    /// syntax-transform hints.
    public static func analyze(gameDirectory: URL) -> Result {
        let fm = FileManager.default
        let (grammar, core) = RubyScriptGrammarSniffer.sniff(gameDirectory: gameDirectory)
        let runtime = BundledRubyRuntime.scan(gameDirectory: gameDirectory, fm: fm)
        let ruby: Ruby
        switch detectRubyVersion(
            gameDirectory: gameDirectory, grammar: grammar, core: core, runtime: runtime, fm: fm)
        {
        case 18: ruby = .ruby18
        case 19: ruby = .ruby19
        default:
            let modern = detectModernRubyScripts(
                grammar: grammar,
                runtime: runtime,
                core: core
            )
            ruby = .ruby31(convertLegacy: !modern)
        }
        return Result(ruby: ruby, grammar: grammar)
    }

    /// A digest of the name, size and date of each file that `analyze` can
    /// read. iOS moves the app's data to a new path on an app update, so
    /// the names are relative to the game folder.
    public static func inputsDigest(gameDirectory: URL) -> String {
        // A folder listing resolves symlinks (`/var` to `/private/var`),
        // and a script that `mkxp.json` names keeps the path it came with.
        let root = gameDirectory.resolvingSymlinksInPath().pathComponents
        let lines = inputFiles(gameDirectory: gameDirectory).map { file in
            // A linked file keeps its own name, because the name of a DLL
            // picks the Ruby.
            let folder = file.deletingLastPathComponent().resolvingSymlinksInPath().pathComponents
            // `mkxp.json` can name a script outside the game folder.
            let shared = zip(root, folder).prefix { $0 == $1 }.count
            let name =
                (Array(repeating: "..", count: root.count - shared) + folder.dropFirst(shared)
                + [file.lastPathComponent]).joined(separator: "/")
            let values = try? file.resourceValues(forKeys: [.fileSizeKey, .contentModificationDateKey])
            let date = values?.contentModificationDate?.timeIntervalSince1970 ?? 0
            return "\(name) \(values?.fileSize ?? -1) \(date)"
        }
        return ContentHash.hex(ofUTF8: lines.sorted().joined(separator: "\n"))
    }

    /// Every file that `analyze` can read. Saves sit beside these files,
    /// and they are not in the list.
    static func inputFiles(gameDirectory: URL) -> [URL] {
        let fm = FileManager.default
        let scripts = ["Scripts.rxdata", "Scripts.rvdata", "Scripts.rvdata2"]
        func files(in folder: String, named names: [String], extensions: Set<String>) -> [URL] {
            ((try? fm.contentsOfDirectory(
                at: gameDirectory.appendingPathComponent(folder),
                includingPropertiesForKeys: nil,
                options: [.skipsHiddenFiles])) ?? [])
                .filter {
                    names.contains($0.lastPathComponent) || extensions.contains($0.pathExtension.lowercased())
                }
        }
        let looseScripts = RubyScriptGrammarSniffer.locateLooseScripts(in: gameDirectory, fm: fm)
        return files(
            in: "", named: scripts,
            extensions: ["ini", "dll", "dylib", "so", "rgssad", "rgss2a", "rgss3a"])
            + files(in: "Data", named: scripts + ["PluginScripts.rxdata"], extensions: ["fpk"])
            + looseScripts
            + files(in: "", named: ["mkxp.json"], extensions: [])
            + RubyScriptGrammarSniffer.locateConfigScripts(in: gameDirectory, besides: looseScripts, fm: fm)
    }

    // MARK: - Ruby version (formerly RubyVersionDetection)

    private static func detectRubyVersion(
        gameDirectory: URL,
        grammar: RubyScriptGrammarSniffer.Result,
        core: RubyScriptGrammarSniffer.CoreScripts,
        runtime: BundledRubyRuntime,
        fm: FileManager
    ) -> Int {
        // Ruby 1.8 and 1.9 cannot parse modern grammar, so modern
        // source outranks a bundled 1.8 or 1.9 DLL.
        if grammar == .modern { return 31 }

        let archiveRuby: Int? =
            switch topLevelRgssArchiveExtension(at: gameDirectory, fm: fm) {
            case "rgssad", "rgss2a": 18
            case "rgss3a": 19
            default: nil
            }
        let libraryRuby: Int? =
            switch rgssLibraryMajor(at: gameDirectory, fm: fm) {
            case 1, 2: 18
            case 3: 19
            default: nil
            }
        let ruby =
            runtime.dispatchVersion
            ?? (grammar == .inconclusive || core == .packed || core == .archived
                ? nil : rubyVersionFromScriptExtension(at: gameDirectory, fm: fm))
            ?? archiveRuby ?? libraryRuby ?? 31
        // Ruby 1.8 has neither the methods nor the grammar of mixed source.
        return grammar == .mixed && ruby == 18 ? 31 : ruby
    }

    // MARK: - Modern Ruby scripts (formerly GameSettings)

    /// The read source outranks packaging. A bundled Ruby 3
    /// runtime says which interpreter the developer shipped, not
    /// which grammar the scripts use: old fangames repackaged on a
    /// modern mkxp-z build carry a Ruby 3 DLL next to 1.8-era
    /// source (Realidea System ships `x64-msvcrt-ruby300.dll` with
    /// `str[i]` byte reads) and need the legacy transform. So
    /// packaging only decides when the sniffer could not read the
    /// live source.
    private static func detectModernRubyScripts(
        grammar: RubyScriptGrammarSniffer.Result,
        runtime: BundledRubyRuntime,
        core: RubyScriptGrammarSniffer.CoreScripts
    ) -> Bool {
        switch grammar {
        case .modern:
            return true
        case .legacy:
            return false
        case .mixed where core == .read || core == .archived:
            return false
        case .mixed, .inconclusive:
            // Without the core, mixed comes from plugin or mkxp.json scripts
            // alone. It rules out Ruby 1.8, but packaging picks the transform.
            return runtime.embedsRuby3 || core == .packed
        }
    }

    // MARK: - Shared helpers

    /// What the game ships as its own Ruby runtime, read once from
    /// the libraries in the game root.
    struct BundledRubyRuntime {
        /// Dispatch version (18, 19, or 31) from a `*ruby<NNN>.dll`
        /// file name. Nil when no such file exists.
        let dispatchVersion: Int?
        /// True when any bundled `.dll`, `.dylib`, or `.so`
        /// carries the `"ruby 3."` version string. Modern custom
        /// engines ship their own runtime (Pokemon Flux's
        /// `x64-msvcrt-ruby310.dll`, macOS bundles'
        /// `libruby.3.x.dylib`). Renaming does not defeat it.
        /// Vanilla 1.8 and 1.9 binaries embed `"ruby 1.8."` or
        /// `"ruby 1.9."`, so RGSS1/2/3 games do not match.
        let embedsRuby3: Bool

        static let none = BundledRubyRuntime(dispatchVersion: nil, embedsRuby3: false)

        static func scan(gameDirectory: URL, fm: FileManager) -> BundledRubyRuntime {
            let libraries = gameDirectory.directoryEntries(
                matchingExtensions: ["dll", "dylib", "so"], fm: fm
            )
            guard !libraries.isEmpty else { return .none }
            return BundledRubyRuntime(
                dispatchVersion: dispatchVersion(in: libraries),
                embedsRuby3: embedsRuby3(in: libraries, fm: fm)
            )
        }

        private static func dispatchVersion(in libraries: [URL]) -> Int? {
            let pattern = #"(?i)(?:^|-|_)ruby(\d{3})\.dll$"#
            guard let regex = try? NSRegularExpression(pattern: pattern) else {
                return nil
            }
            var bestMajor = -1
            var bestMinor = -1
            for url in libraries {
                let name = url.lastPathComponent
                let nsName = name as NSString
                let range = NSRange(location: 0, length: nsName.length)
                guard let m = regex.firstMatch(in: name, options: [], range: range),
                    m.numberOfRanges >= 2
                else { continue }
                let digits = nsName.substring(with: m.range(at: 1))
                guard digits.count == 3,
                    let first = digits.first,
                    let major = Int(String(first)),
                    let minor = Int(String(digits[digits.index(after: digits.startIndex)]))
                else {
                    continue
                }
                if major > bestMajor || (major == bestMajor && minor > bestMinor) {
                    bestMajor = major
                    bestMinor = minor
                }
            }
            guard bestMajor >= 0 else { return nil }
            switch bestMajor {
            case 1:
                return bestMinor <= 8 ? 18 : 19
            default:
                return 31
            }
        }

        private static func embedsRuby3(in libraries: [URL], fm: FileManager) -> Bool {
            let modernRubyMarker = Data("ruby 3.".utf8)
            let scanBudget = 64 * 1024 * 1024
            for url in libraries {
                guard let attrs = try? fm.attributesOfItem(atPath: url.path),
                    let size = attrs[.size] as? Int,
                    size <= scanBudget,
                    let data = try? Data(contentsOf: url, options: .alwaysMapped)
                else { continue }
                if data.range(of: modernRubyMarker) != nil { return true }
            }
            return false
        }
    }

    private static func rubyVersionFromScriptExtension(
        at gameDirectory: URL,
        fm: FileManager
    ) -> Int? {
        let candidates = [
            gameDirectory,
            gameDirectory.appendingPathComponent("Data"),
        ]
        for dir in candidates {
            // RPG Maker XP and VX both shipped Ruby 1.8. VX Ace
            // moved to 1.9.
            if fm.fileExists(atPath: dir.appendingPathComponent("Scripts.rxdata").path)
                || fm.fileExists(atPath: dir.appendingPathComponent("Scripts.rvdata").path)
            {
                return 18
            }
            if fm.fileExists(atPath: dir.appendingPathComponent("Scripts.rvdata2").path) {
                return 19
            }
        }
        return nil
    }

    private static func topLevelRgssArchiveExtension(
        at gameDirectory: URL,
        fm: FileManager
    ) -> String? {
        RGSSArchive.mountable(in: gameDirectory, fm: fm)?.pathExtension.lowercased()
    }

    private static func rgssLibraryMajor(
        at gameDirectory: URL,
        fm: FileManager
    ) -> Int? {
        let iniURL = gameDirectory.appendingPathComponent("Game.ini")
        guard
            let value = GameINI.parseINIValue(
                in: iniURL,
                section: "game",
                key: "library")
        else {
            return nil
        }
        let upper = value.uppercased()
        guard let range = upper.range(of: "RGSS") else { return nil }
        let after = upper[range.upperBound...]
        guard let firstDigit = after.first else { return nil }
        return firstDigit.hexDigitValue
    }
}
