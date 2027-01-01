// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Mateo M. Additional terms apply: see ADDITIONAL-TERMS.md.

import Foundation

/// Tells whether the EasyRPG core can run a folder.
///
/// An RPG Maker 2000 or 2003 game keeps its database in `RPG_RT.ldb` and
/// its map list in `RPG_RT.lmt`. These games come from Windows, so every
/// name here matches without case.
public enum EasyRpgGame {

    public static func isGameRoot(_ url: URL, fileManager: FileManager = .default) -> Bool {
        guard let names = try? fileManager.contentsOfDirectory(atPath: url.path) else { return false }
        return Set(["rpg_rt.ldb", "rpg_rt.lmt"]).isSubset(of: names.map { $0.lowercased() })
    }

    /// The title the game shows in its window, from `RPG_RT.ini`.
    public static func title(at url: URL) -> String? {
        file("RPG_RT.ini", in: url).flatMap {
            GameINI.parseINIValue(in: $0, section: "RPG_RT", key: "GameTitle", encoding: encoding(at: url))
        }
    }

    /// The picture behind the title screen. A game that uses the one of
    /// the RTP has none of its own. The maker also has an XYZ format,
    /// which the system can't read.
    public static func titlePicture(at url: URL) -> URL? {
        guard
            let bytes = systemField(SystemField.titleName, at: url), 1...maxFileNameLength ~= bytes.count,
            let folder = file("Title", in: url)
        else { return nil }
        return fileNames(from: bytes, encoding: encoding(at: url)).lazy
            .flatMap { ["\($0).bmp", "\($0).png"] }
            .compactMap { file($0, in: folder) }
            .first
    }

    /// The sound font that the game ships for EasyRPG Player.
    public static func soundFont(at url: URL) -> URL? {
        file("easyrpg.soundfont", in: url)
    }

    public static func is2003(at url: URL) -> Bool {
        systemField(SystemField.makerVersion, at: url).flatMap { number in
            var bytes = number
            return readNumber(&bytes)
        } == 2003
    }

    /// The RTP of the version that made the game, when the game uses files
    /// of it without a copy of its own. Only the system settings are read,
    /// because every game has them and most games keep some of the RTP's
    /// sounds there.
    public static func missingRTP(at url: URL) -> RTPPackage? {
        let ini = file("RPG_RT.ini", in: url)
        let hasOwnCopy =
            ini.flatMap { GameINI.parseINIValue(in: $0, section: "RPG_RT", key: "FullPackageFlag") } == "1"
        guard !hasOwnCopy, let system = databaseChunk(systemChunk, at: url) else { return nil }
        let encoding = encoding(at: url)
        var stems: [String: Set<String>] = [:]
        let isMissingFile = system.contains { field in
            guard let (folder, name) = SystemField.assetName(field), !name.isEmpty,
                name.count <= maxFileNameLength, !name.elementsEqual("(OFF)".utf8)
            else { return false }
            let found = stems[folder] ?? fileStems(in: folder, at: url)
            stems[folder] = found
            return found.isDisjoint(with: fileNames(from: name, encoding: encoding).map { $0.lowercased() })
        }
        guard isMissingFile else { return nil }
        return is2003(at: url) ? .rpg2003 : .rpg2000
    }

    private static func fileStems(in folder: String, at url: URL) -> Set<String> {
        let names =
            file(folder, in: url).flatMap { try? FileManager.default.contentsOfDirectory(atPath: $0.path) }
        return Set((names ?? []).map { ($0 as NSString).deletingPathExtension.lowercased() })
    }

    /// The bytes of a name can fit two encodings, and only one of them
    /// gives a file that is there.
    private static func fileNames(from bytes: Data, encoding: String.Encoding?) -> [String] {
        [encoding.flatMap { String(data: bytes, encoding: $0) }, bytes.decodeAsLooseText()]
            .compactMap { $0 }
    }

    /// A game does not say which Windows code page its text has, unless a
    /// player or a translator wrote it in the INI file for EasyRPG Player.
    /// The title is too short to tell, so the words of the game's menus do.
    private static func encoding(at url: URL) -> String.Encoding? {
        #if canImport(Darwin)
        if let ini = file("RPG_RT.ini", in: url),
            let value = GameINI.parseINIValue(in: ini, section: "EasyRPG", key: "Encoding"),
            let encoding = UInt32(value).flatMap(encoding(ofCodePage:))
        {
            return encoding
        }
        let words = menuWords(at: url)
        guard words.contains(where: { $0 >= 0x80 }) else { return nil }
        let detected = NSString.stringEncoding(
            for: words,
            encodingOptions: [
                .suggestedEncodingsKey: codePages.compactMap(encoding(ofCodePage:)).map(\.rawValue),
                .useOnlySuggestedEncodingsKey: true,
                .allowLossyKey: false,
            ],
            convertedString: nil, usedLossyConversion: nil)
        return detected == 0 ? nil : String.Encoding(rawValue: detected)
        #else
        return nil
        #endif
    }

    #if canImport(Darwin)
    /// Central European, Japanese, Western, Cyrillic, Korean, simplified
    /// Chinese and traditional Chinese. The system prefers a later one when
    /// two fit, so a Spanish game must not have 1250 after 1252.
    private static let codePages: [UInt32] = [1250, 932, 1252, 1251, 949, 936, 950]

    private static func encoding(ofCodePage codePage: UInt32) -> String.Encoding? {
        let encoding = CFStringConvertWindowsCodepageToEncoding(codePage)
        guard encoding != kCFStringEncodingInvalidId else { return nil }
        return String.Encoding(rawValue: CFStringConvertEncodingToNSStringEncoding(encoding))
    }
    #endif

    private static func file(_ name: String, in folder: URL) -> URL? {
        let names = (try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? []
        return names.first { $0.caseInsensitiveCompare(name) == .orderedSame }
            .map { folder.appendingPathComponent($0) }
    }

    // MARK: - The database

    /// The field numbers of liblcf (generator/csv/fields.csv).
    private enum SystemField {
        static let makerVersion = 0x0A
        static let titleName = 0x11
        private static let gameOverName = 0x12
        private static let systemName = 0x13
        private static let music = 0x1F...0x26
        private static let sounds = 0x29...0x34
        private static let audioName = 0x01

        /// The folder and the name of the file that a field gives.
        static func assetName(_ field: (id: Int, bytes: Data)) -> (folder: String, name: Data)? {
            switch field.id {
            case titleName: return ("Title", field.bytes)
            case gameOverName: return ("GameOver", field.bytes)
            case systemName: return ("System", field.bytes)
            case music, sounds:
                let name = ChunkList(field.bytes).first { $0.id == audioName }?.bytes
                return name.map { (music.contains(field.id) ? "Music" : "Sound", $0) }
            default: return nil
            }
        }
    }

    private static let systemChunk = 0x16
    private static let termsChunk = 0x15
    /// From "Save" to "No" in the terms of a database.
    private static let menuTerms = 0x6E...0x99

    /// The longest name that a file can have on Apple's file systems.
    private static let maxFileNameLength = 255

    /// More than any list in a real database has. A damaged file can
    /// have millions of empty chunks.
    private static let maxChunkCount = 1_000

    private static func systemField(_ field: Int, at url: URL) -> Data? {
        databaseChunk(systemChunk, at: url)?.first { $0.id == field }?.bytes
    }

    private static func menuWords(at url: URL) -> Data {
        let terms = databaseChunk(termsChunk, at: url)?.filter {
            menuTerms.contains($0.id) && $0.bytes.count <= maxFileNameLength
        }
        return Data((terms ?? []).map(\.bytes).joined(separator: " ".utf8))
    }

    private static func databaseChunk(_ number: Int, at url: URL) -> ChunkList? {
        guard
            let database = file("RPG_RT.ldb", in: url),
            var bytes = try? Data(contentsOf: database, options: .mappedIfSafe),
            let headerLength = readNumber(&bytes), headerLength <= bytes.count,
            bytes.prefix(headerLength).elementsEqual("LcfDataBase".utf8)
        else { return nil }
        return ChunkList(bytes.dropFirst(headerLength)).first { $0.id == number }
            .map { ChunkList($0.bytes) }
    }

    /// Each chunk is its number, its length, and its bytes. The number 0
    /// ends the list.
    private struct ChunkList: Sequence, IteratorProtocol {
        private var bytes: Data
        private var count = 0

        init(_ bytes: Data) { self.bytes = bytes }

        mutating func next() -> (id: Int, bytes: Data)? {
            guard count < maxChunkCount,
                let id = readNumber(&bytes), id != 0,
                let length = readNumber(&bytes), length <= bytes.count
            else { return nil }
            defer {
                bytes = bytes.dropFirst(length)
                count += 1
            }
            return (id, bytes.prefix(length))
        }
    }

    /// Seven bits in each byte, the highest first. The top bit of a byte
    /// says that another one follows.
    private static func readNumber(_ bytes: inout Data) -> Int? {
        var number = 0
        for _ in 0..<5 {
            guard let byte = bytes.popFirst() else { return nil }
            number = number << 7 | Int(byte & 0x7F)
            if byte & 0x80 == 0 { return number }
        }
        return nil
    }
}
