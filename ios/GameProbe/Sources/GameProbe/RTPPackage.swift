// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Mateo M. Additional terms apply: see ADDITIONAL-TERMS.md.

import Foundation

/// The RPG Maker RTPs that Empo can import. The raw value is the name
/// that `Game.ini` gives, and the name of the folder of the copy. A 2000
/// or 2003 game names no RTP, so these have the name that their installer
/// writes to the Windows registry.
public enum RTPPackage: String, CaseIterable, Sendable, Identifiable {
    case rpg2000 = "RPG2000"
    case rpg2003 = "RPG2003"
    case xp = "Standard"
    case vx = "RPGVX"
    case vxAce = "RPGVXAce"

    public var id: String { rawValue }

    public init?(gameINIValue: String) {
        let value = gameINIValue.trimmingCharacters(in: .whitespaces)
        guard
            let package = Self.allCases.first(where: {
                $0.rawValue.caseInsensitiveCompare(value) == .orderedSame
            })
        else { return nil }
        self = package
    }

    public var engineName: String {
        switch self {
        case .rpg2000: "RPG Maker 2000"
        case .rpg2003: "RPG Maker 2003"
        case .xp: "RPG Maker XP"
        case .vx: "RPG Maker VX"
        case .vxAce: "RPG Maker VX Ace"
        }
    }

    /// The folders of the 2000 and 2003 RTPs, which have no Graphics and
    /// no Audio folder.
    static let folders2000: Set<String> = [
        "backdrop", "battle", "charset", "chipset", "faceset", "gameover", "monster", "music",
        "panorama", "picture", "sound", "system", "title",
    ]
    private static let folders2003: Set<String> = [
        "battle2", "battlecharset", "battleweapon", "frame", "movie", "system2",
    ]

    /// The folders that a copy can have, in lowercase.
    var folders: Set<String> {
        switch self {
        case .rpg2000: Self.folders2000
        case .rpg2003: Self.folders2000.union(Self.folders2003)
        case .xp, .vx, .vxAce: ["audio", "graphics", "fonts"]
        }
    }

    /// The folders that every copy has.
    var requiredFolders: Set<String> {
        switch self {
        case .rpg2000, .rpg2003: ["charset", "chipset"]
        case .xp, .vx, .vxAce: ["audio", "graphics"]
        }
    }

    static func detect(folders: Set<String>) -> RTPPackage? {
        let names = Set(folders.map { $0.lowercased() })
        guard names.isSuperset(of: ["charset", "chipset"]) else { return nil }
        return names.isDisjoint(with: folders2003) ? .rpg2000 : .rpg2003
    }

    /// Each RTP has a Graphics folder that the others do not have.
    /// VX Ace also has `Faces`, so `Titles1` is checked first.
    static func detect(graphicsFolders: Set<String>) -> RTPPackage? {
        let names = Set(graphicsFolders.map { $0.lowercased() })
        if names.contains("titles1") { return .vxAce }
        if names.contains("windowskins") { return .xp }
        if names.contains("faces") { return .vx }
        return nil
    }
}
