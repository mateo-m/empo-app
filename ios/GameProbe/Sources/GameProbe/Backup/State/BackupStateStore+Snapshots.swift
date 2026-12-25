import Foundation

/// What one device namespace holds on one target: the newest
/// manifest per stream and the snapshot ledger the restore picker
/// reads.
extension BackupStateStore {

    // MARK: - Manifests

    /// The next run diffs against this manifest and reuses the blobs
    /// it names. The sweep never deletes those, because the manifest
    /// is still on the target.
    public func recordUploadedManifest(
        _ manifest: SnapshotManifest,
        snapshotId: String,
        targetId: String,
        uploadedAt: Date
    ) throws {
        let gameKey = manifest.gameKey
        let payload = try manifest.jsonData()
        try database.transaction {
            try database.run(
                """
                INSERT INTO uploaded_manifest
                    (targetId, gameKey, snapshotId, manifest, uploadedAt)
                VALUES (?, ?, ?, ?, ?)
                ON CONFLICT (targetId, gameKey) DO UPDATE SET
                    snapshotId = excluded.snapshotId,
                    manifest = excluded.manifest,
                    uploadedAt = excluded.uploadedAt
                """,
                [
                    .text(targetId), .text(gameKey), .text(snapshotId),
                    .blob(payload), .real(uploadedAt.timeIntervalSince1970),
                ])
            try database.run(
                """
                INSERT INTO manifest_size (targetId, gameKey, bytes) VALUES (?, ?, ?)
                ON CONFLICT (targetId, gameKey) DO UPDATE SET bytes = excluded.bytes
                """,
                [.text(targetId), .text(gameKey), .integer(manifest.totalSize)])
        }
    }

    public func lastUploadedManifest(
        targetId: String, gameKey: String
    ) throws -> UploadedManifestRecord? {
        let rows = try database.query(
            """
            SELECT snapshotId, manifest, uploadedAt FROM uploaded_manifest
            WHERE targetId = ? AND gameKey = ?
            """,
            [.text(targetId), .text(gameKey)])
        // The target holds the same manifest, so a row this build cannot
        // decode counts as no earlier snapshot of this game only.
        guard let row = rows.first,
            let snapshotId = row[0].string,
            let payload = row[1].data,
            let uploadedAt = row[2].double,
            let manifest = try? SnapshotManifest.decode(json: payload)
        else { return nil }
        return UploadedManifestRecord(
            targetId: targetId,
            gameKey: gameKey,
            snapshotId: snapshotId,
            manifest: manifest,
            uploadedAt: Date(timeIntervalSince1970: uploadedAt))
    }

    /// Drops the diff base for one stream, so the next run writes
    /// a full snapshot. The delete of 5.13 calls it.
    public func clearUploadedManifest(targetId: String, gameKey: String) throws {
        try database.run(
            "DELETE FROM uploaded_manifest WHERE targetId = ? AND gameKey = ?",
            [.text(targetId), .text(gameKey)])
    }

    // MARK: - Manifest sizes

    /// What the newest manifest of one game holds on one target.
    public func storedBytes(targetId: String, gameKey: String) throws -> Int64 {
        let rows = try database.query(
            "SELECT bytes FROM manifest_size WHERE targetId = ? AND gameKey = ?",
            [.text(targetId), .text(gameKey)])
        return try rows.first?[0].int64 ?? decodedSize(targetId: targetId, gameKey: gameKey) ?? 0
    }

    func decodedSize(targetId: String, gameKey: String) throws -> Int64? {
        try lastUploadedManifest(targetId: targetId, gameKey: gameKey)?.manifest.totalSize
    }

    /// Saves the size of each manifest from before version 8.
    ///
    /// It decodes every one of them, so call it off the main thread.
    /// Each size is its own write, so a kill keeps the sizes already
    /// saved and the next call goes on from there.
    public func saveMissingManifestSizes() throws {
        let rows = try database.query(
            """
            SELECT m.targetId, m.gameKey FROM uploaded_manifest AS m
            LEFT JOIN manifest_size AS s ON s.targetId = m.targetId AND s.gameKey = m.gameKey
            WHERE s.bytes IS NULL
            """)
        for row in rows {
            guard let targetId = row[0].string, let gameKey = row[1].string,
                let record = try lastUploadedManifest(targetId: targetId, gameKey: gameKey)
            else { continue }
            try saveMissingSize(of: record)
        }
    }

    /// A run can replace or delete the manifest while its size is
    /// counted, so the write needs the same snapshot and no size.
    func saveMissingSize(of record: UploadedManifestRecord) throws {
        try database.run(
            """
            INSERT INTO manifest_size (targetId, gameKey, bytes)
            SELECT targetId, gameKey, ? FROM uploaded_manifest
            WHERE targetId = ? AND gameKey = ? AND snapshotId = ?
            ON CONFLICT DO NOTHING
            """,
            [
                .integer(record.manifest.totalSize), .text(record.targetId), .text(record.gameKey),
                .text(record.snapshotId),
            ])
    }

    // MARK: - The snapshot ledger

    /// The snapshot ids one stream holds on one target, per SPEC
    /// 5.10.
    ///
    /// The prune of 5.10 reads this instead of listing, because
    /// `list` has five callers and the prune is not one of them, per
    /// 8.1. A rebuilt cache knows fewer ids and therefore prunes
    /// less, which loses nothing: the sweep of 5.11 still reclaims
    /// the blobs, and a manifest nobody deletes still restores.
    ///
    /// The manifest does not carry the one-off mark, so a rebuild records a snapshot again without it,
    /// and a saved mark stays.
    public func recordSnapshot(_ entry: SnapshotLedgerEntry) throws {
        try database.run(
            """
            INSERT INTO snapshot_ledger
                (targetId, gameKey, snapshotId, createdAt, oneOff)
            VALUES (?, ?, ?, ?, ?)
            ON CONFLICT (targetId, gameKey, snapshotId) DO UPDATE SET
                createdAt = excluded.createdAt,
                oneOff = MAX(oneOff, excluded.oneOff)
            """,
            [
                .text(entry.targetId), .text(entry.gameKey), .text(entry.snapshotId),
                .real(entry.createdAt.timeIntervalSince1970),
                .integer(entry.isOneOff ? 1 : 0),
            ])
    }

    /// Every snapshot the ledger holds for one stream, oldest first.
    public func snapshots(targetId: String, gameKey: String) throws -> [SnapshotLedgerEntry] {
        let rows = try database.query(
            """
            SELECT snapshotId, createdAt, oneOff FROM snapshot_ledger
            WHERE targetId = ? AND gameKey = ? ORDER BY snapshotId
            """,
            [.text(targetId), .text(gameKey)])
        return rows.compactMap { row in
            guard let snapshotId = row[0].string,
                let createdAt = row[1].double,
                let oneOff = row[2].int64
            else { return nil }
            return SnapshotLedgerEntry(
                targetId: targetId,
                gameKey: gameKey,
                snapshotId: snapshotId,
                createdAt: Date(timeIntervalSince1970: createdAt),
                isOneOff: oneOff != 0)
        }
    }

    public func removeSnapshots(
        targetId: String, gameKey: String, snapshotIds: [String]
    ) throws {
        try database.transaction {
            for id in snapshotIds {
                try database.run(
                    """
                    DELETE FROM snapshot_ledger
                    WHERE targetId = ? AND gameKey = ? AND snapshotId = ?
                    """,
                    [.text(targetId), .text(gameKey), .text(id)])
            }
        }
    }
}
