// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Mateo M. Additional terms apply: see ADDITIONAL-TERMS.md.

import Foundation

/// Pure collision policy for import planning: given a game title
/// and the current library state, decide whether the import is a
/// fresh install, an in-place update, or a refusal. The app-side
/// `planImports` maps outcomes to plans and user-facing alerts.
///
/// The library invariant is one container per title - some games
/// derive their data locations from the title in their INI, so a
/// suffixed duplicate (`Testing 2`) would still call itself
/// "Testing" and read the other copy's data. Suffixed names are
/// therefore never produced. Every collision resolves to an update
/// or a refusal.
public enum ImportNameResolution {

    public struct Context: Sendable {
        /// Installed container names keyed by lowercased name.
        public let installedNamesByKey: [String: String]
        /// Lowercased names of imports currently in flight.
        public let inFlightKeys: Set<String>
        /// Lowercased folder names of games whose deletion still runs.
        public let deletingKeys: Set<String>
        /// Lowercased folder names of the currently open
        /// (playing/paused) games. Compared case-insensitively like
        /// every other name in this policy - the strings all come
        /// from the same folder listing today, but the guard that
        /// keeps a running game's files from being swapped must not
        /// depend on that staying true.
        public let openGameKeys: Set<String>

        public init(
            installedFolderNames: [String],
            inFlightNames: [String],
            deletingNames: [String],
            openGameNames: [String]
        ) {
            self.installedNamesByKey = Dictionary(
                installedFolderNames.map { ($0.lowercased(), $0) },
                uniquingKeysWith: { first, _ in first }
            )
            self.inFlightKeys = Set(inFlightNames.map { $0.lowercased() })
            self.deletingKeys = Set(deletingNames.map { $0.lowercased() })
            self.openGameKeys = Set(openGameNames.map { $0.lowercased() })
        }
    }

    public enum Outcome: Equatable, Sendable {
        case fresh(folderName: String)
        case update(installedFolderName: String)
        case refusedInFlight
        case refusedDeleting
        case refusedDuplicateInBatch
        case refusedOpenGame
    }

    /// Resolve one selection. `reservedBatchKeys` carries the
    /// lowercased names claimed by earlier selections in the same
    /// batch. Accepted outcomes (fresh/update) reserve their name,
    /// refusals don't.
    public static func resolve(
        title: String,
        context: Context,
        reservedBatchKeys: inout Set<String>
    ) -> Outcome {
        let preferred = GameFolderName.sanitize(title)
        let key = preferred.lowercased()

        if context.inFlightKeys.contains(key) {
            return .refusedInFlight
        }

        if context.deletingKeys.contains(key) {
            return .refusedDeleting
        }

        // The open-game guard applies to fresh installs too: a
        // running game whose container dropped out of the installed
        // list (mid-scan, broken remnant) must not have its folder
        // claimed while the engine holds files inside it.
        if context.openGameKeys.contains(key) {
            return .refusedOpenGame
        }

        if !reservedBatchKeys.contains(key),
            let installed = context.installedNamesByKey[key]
        {
            reservedBatchKeys.insert(key)
            return .update(installedFolderName: installed)
        }

        if reservedBatchKeys.contains(key) {
            return .refusedDuplicateInBatch
        }

        reservedBatchKeys.insert(key)
        return .fresh(folderName: preferred)
    }
}
