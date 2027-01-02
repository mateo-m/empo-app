// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Mateo M. Additional terms apply: see ADDITIONAL-TERMS.md.

import Foundation

/// Case-insensitive reuse of existing directory names.
///
/// The shared data tree lives on case-sensitive APFS, but desktop
/// mkxp-z's save-sharing contract grew up on case-insensitive
/// Windows: a release whose INI title changed only in case still
/// finds its saves there. Empo honors that by reusing an existing
/// sibling that matches case-insensitively instead of creating a
/// case-variant twin next to it.
public enum DirectoryNameMatch {

    /// `name` when it exists verbatim in `existing` (or nothing
    /// matches). Otherwise the first existing case-insensitive
    /// variant, picked in sorted order so the choice is stable
    /// across launches. Otherwise an existing mojibake variant
    /// from an era when `decodeAsLooseText` misread INI titles
    /// (`legacyMojibakeRendering`). Installs from that era hold
    /// saves under the mojibake name, and the corrected title must
    /// keep pointing at them.
    ///
    /// The last rule does the same job for invisible variation
    /// selectors. A title that carried one produced a directory
    /// with the selector in its name. The sanitizer now drops the
    /// selector, so the clean name must still find that directory.
    ///
    /// `title` is the INI title `name` was made from, when it was.
    public static func preferringExisting(
        _ name: String, among existing: [String], title: String? = nil
    ) -> String {
        if existing.contains(name) { return name }
        let key = name.lowercased()
        if let caseVariant = existing.sorted().first(where: { $0.lowercased() == key }) {
            return caseVariant
        }
        if let legacy = [legacyMojibakeRendering(of: name), title.flatMap(legacyFolderName(ofTitle:))]
            .compactMap({ $0 }).first(where: existing.contains)
        {
            return legacy
        }
        if let invisible = existing.sorted().first(where: {
            $0 != name && $0.strippingInvisibleVariants() == name
        }) {
            return invisible
        }
        return name
    }

    /// The name a title got under an old decode chain. A Windows-1252
    /// title read back as Shift-JIS, and a Chinese title read as
    /// Windows-1252 or Latin-1 ("黑暗灵魂" -> "ºÚ°µÁé»ê"). Nil when the
    /// round trip fails or changes nothing.
    public static func legacyMojibakeRendering(of name: String) -> String? {
        shiftJISRendering(of: name) ?? preGB18030Rendering(of: name)
    }

    /// The folder name an old decode chain gave a game with this INI
    /// title: the old reading of the whole title, cut to the folder name
    /// limit afterwards. A cut title can read differently from the whole
    /// one (黑暗 repeated reads as half-width kana), so only the whole
    /// title finds the folder of a long title.
    public static func legacyFolderName(ofTitle title: String) -> String? {
        legacyMojibakeRendering(of: title).map(GameFolderName.sanitize)
    }

    private static func shiftJISRendering(of name: String) -> String? {
        guard let bytes = name.data(using: .windowsCP1252),
            String(data: bytes, encoding: .utf8) == nil,
            let mojibake = String(data: bytes, encoding: .shiftJIS),
            mojibake != name
        else { return nil }
        return mojibake
    }

    /// The folder name that the decode chain of v0.15 and before gave
    /// a title that the decoder reads as GB 18030 today.
    private static func preGB18030Rendering(of name: String) -> String? {
        guard let bytes = Data.gb18030.flatMap({ name.data(using: $0) }),
            bytes.decodeAsLooseText() == name,
            let old = bytes.decodeAsLooseTextBeforeGB18030(),
            case let folder = GameFolderName.sanitize(old), folder != name
        else { return nil }
        return folder
    }
}
