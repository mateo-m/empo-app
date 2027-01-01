// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Mateo M. Additional terms apply: see ADDITIONAL-TERMS.md.

import Foundation

/// Detection of "portable mode" saves: save files some games keep
/// NEXT TO their game files instead of in `System.data_directory`.
/// The deletion rescue moves these out of the doomed `Game/` tree.
/// Nothing else may touch them - a still-installed game needs them
/// exactly where they are.
///
/// Every RGSS save is a Ruby `Marshal` dump, and every Marshal
/// stream starts with the version bytes `0x04 0x08` - Essentials
/// writes saves with a bare `Marshal.dump`, no wrapper. Save STEMS
/// vary wildly across games (`Game`, `Save1`, `Uranium_1`,
/// `save_0_backup_1`, localized stems), but the extension family
/// and the Marshal magic are stable. A false positive here merely
/// preserves a file in the shared data directory. A false negative
/// deletes a player's save - so the signals form a union:
///
///   - Regular files at the game root with RGSS save extensions
///     (`.rxdata`, `.rvdata`, `.rvdata2`, `.bak` wrappers) - by
///     name, so even a truncated save or backup is preserved.
///   - Regular files at the game root with a generic save
///     extension (`.sav`, `.save`, `.savedata`) or a save-shaped
///     stem (`save`, `save1`, `savefile2`, ...), whatever the
///     extension. SPEC 3.6 of the cloud-backup design asks for
///     these before ship, and the backup set of ticket 003 reads
///     the same signals this rescue reads.
///   - Regular files at the game root whose first two bytes are
///     the Marshal magic, whatever their name.
///   - Root directories with conventional save-folder names,
///     taken whole.
///   - Any other root directory that CONTAINS a save-shaped file
///     (by extension or magic) among its immediate children,
///     taken whole - this covers renamed or localized save
///     folders without a name list.
///
/// Engine directories (`Data/`, `Graphics/`, ...) are never
/// entered: `Data/Scripts.rxdata` and friends are Marshal too,
/// but they are game assets, not saves. Nor are the folders of a
/// Ren'Py game, which can hold a script named `save.rpyc`. An RPG
/// Maker 2000 or 2003 game has its assets in many more folders, so
/// there a picture, a sound or a movie such as `Picture/save1.png`
/// is never a save.
public enum PortableGameSaves {

    private static let saveFolderNames: Set<String> = [
        "save", "saves", "save data", "savedata", "save game",
        "save games", "savegame", "savegames", "saved games",
        "saved_games", "save files", "savefiles", "save_data",
    ]

    /// Generic save extensions outside the RGSS family. A fangame
    /// that rolls its own save writer nearly always lands on one of
    /// these.
    private static let saveExtensions: Set<String> = [
        "sav", "save", "savedata", "savegame",
    ]

    /// Stems that name a save whatever the extension carries:
    /// `save.dat`, `savefile.bin`, `save_3` with no extension. A
    /// trailing number is a slot, so it is stripped before the
    /// match.
    private static let saveStems: Set<String> = [
        "save", "saves", "savefile", "savedata", "savegame",
        "save_data", "save_file", "save_game", "gamesave",
        "game_save",
    ]

    private static let engineFolderNames: Set<String> = [
        "data", "graphics", "audio", "fonts", "system", "movies",
    ]

    private static let mediaExtensions: Set<String> = [
        "avi", "bmp", "flac", "it", "mid", "midi", "mod", "mp3", "mpeg",
        "mpg", "oga", "ogg", "opus", "png", "s3m", "wav", "wma", "wmv",
        "xm", "xyz",
    ]

    /// The folders of a Ren'Py release besides `saves`.
    private static let renpyFolderNames: Set<String> = ["game", "renpy", "lib"]

    /// Names (not paths) of the portable-save entries at `gameRoot`,
    /// sorted for determinism. Empty when the root is missing.
    public static func entryNames(
        atGameRoot gameRoot: URL,
        fm: FileManager = .default
    ) -> [String] {
        guard let entries = try? fm.contentsOfDirectory(atPath: gameRoot.path) else {
            return []
        }
        let ignoredExtensions = EasyRpgGame.isGameRoot(gameRoot, fileManager: fm) ? mediaExtensions : []
        let engineFolders =
            RenpyGame.isGameRoot(gameRoot, fileManager: fm)
            ? engineFolderNames.union(renpyFolderNames) : engineFolderNames
        return entries.filter { name in
            let url = gameRoot.appendingPathComponent(name)
            var isDirectory: ObjCBool = false
            guard fm.fileExists(atPath: url.path, isDirectory: &isDirectory) else {
                return false
            }
            if isDirectory.boolValue {
                let lowered = name.lowercased()
                if engineFolders.contains(lowered) { return false }
                if saveFolderNames.contains(lowered) { return true }
                return containsSaveShapedFile(url, ignoredExtensions: ignoredExtensions, fm: fm)
            }
            return isSaveShapedFile(name: name, at: url, ignoredExtensions: ignoredExtensions)
        }.sorted()
    }

    /// First two bytes are Ruby Marshal's version magic `0x04 0x08`.
    static func hasMarshalMagic(_ url: URL) -> Bool {
        guard let handle = try? FileHandle(forReadingFrom: url) else { return false }
        defer { try? handle.close() }
        guard let bytes = try? handle.read(upToCount: 2), bytes.count == 2 else {
            return false
        }
        return bytes[bytes.startIndex] == 0x04 && bytes[bytes.startIndex + 1] == 0x08
    }

    private static func isSaveShapedFile(
        name: String, at url: URL, ignoredExtensions: Set<String>
    ) -> Bool {
        // A restore keeps the save it replaced as `Save01.lsd.empo-displaced.bak`.
        // A later restore can do the same to that copy.
        var name = name
        while true {
            if let original = DisplacedCopy.originalName(ofDisplaced: name) {
                name = original
            } else if (name as NSString).pathExtension.lowercased() == "bak" {
                name = (name as NSString).deletingPathExtension
            } else {
                break
            }
        }
        if ignoredExtensions.contains((name as NSString).pathExtension.lowercased()) { return false }
        if ConcatenatedSaveRecovery.isSaveFilename(name) { return true }
        if hasGenericSaveName(name) { return true }
        return hasMarshalMagic(url)
    }

    /// The generic save signals of SPEC 3.6: a save extension, or a
    /// save-shaped stem with any extension. A trailing `.bak` is
    /// stripped first, the way the RGSS check strips it.
    static func hasGenericSaveName(_ name: String) -> Bool {
        var lower = name.lowercased()
        while lower.hasSuffix(".bak") {
            lower = String(lower.dropLast(4))
        }
        guard !lower.isEmpty, !lower.hasPrefix(".") else { return false }

        let parts = lower.split(separator: ".", omittingEmptySubsequences: false)
        if parts.count > 1, let last = parts.last, saveExtensions.contains(String(last)) {
            return true
        }
        let stem = parts.count > 1 ? parts.dropLast().joined(separator: ".") : lower
        return saveStems.contains(slotNumberRemoved(from: stem))
    }

    /// `save_3` -> `save`, `save1` -> `save`. The separator before
    /// the number is optional, and a stem that is only digits stays
    /// as it is.
    private static func slotNumberRemoved(from stem: String) -> String {
        var trimmed = Substring(stem)
        while let last = trimmed.last, last.isNumber {
            trimmed = trimmed.dropLast()
        }
        if let last = trimmed.last, last == "_" || last == "-" || last == " " {
            trimmed = trimmed.dropLast()
        }
        return trimmed.isEmpty ? stem : String(trimmed)
    }

    private static func containsSaveShapedFile(
        _ directory: URL, ignoredExtensions: Set<String>, fm: FileManager
    ) -> Bool {
        guard let children = try? fm.contentsOfDirectory(atPath: directory.path) else {
            return false
        }
        return children.contains { child in
            let url = directory.appendingPathComponent(child)
            var isDirectory: ObjCBool = false
            guard fm.fileExists(atPath: url.path, isDirectory: &isDirectory),
                !isDirectory.boolValue
            else { return false }
            return isSaveShapedFile(name: child, at: url, ignoredExtensions: ignoredExtensions)
        }
    }
}
