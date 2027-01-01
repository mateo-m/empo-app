// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Mateo M. Additional terms apply: see ADDITIONAL-TERMS.md.

import Foundation
import Json5

/// The engine parses game configs such as `mkxp.json` and `gamepad.json`
/// with json5pp `parse5`. The launcher must accept the same input, or
/// the Swift side drops a config that the engine uses. The `Json5`
/// package wraps the engine's own json5pp parser for this.
public enum JSON5LiteParser {

    public static func parseObject(_ raw: String) -> [String: Any]? {
        try? parseObjectReportingSyntaxError(withoutByteOrderMark(raw))
    }

    public static func parseObjectReportingSyntaxError(_ raw: String) throws -> [String: Any]? {
        let strict = try Json5.normalizeToStrictJSON(raw)
        return (try? JSONSerialization.jsonObject(with: Data(strict.utf8))) as? [String: Any]
    }

    public static func decode<T: Decodable>(_ type: T.Type, from raw: String) -> T? {
        guard let strict = try? Json5.normalizeToStrictJSON(withoutByteOrderMark(raw)) else { return nil }
        return try? JSONDecoder().decode(T.self, from: Data(strict.utf8))
    }

    /// Some Windows editors start a file with a byte order mark.
    /// json5pp refuses it, and older iOS versions keep it in the text
    /// that `String(data:encoding:)` returns.
    private static func withoutByteOrderMark(_ raw: String) -> String {
        let scalars = raw.unicodeScalars
        return scalars.first == "\u{FEFF}" ? String(scalars.dropFirst()) : raw
    }
}
