import Foundation

/// One object as `list` reports it, per SPEC 8.1.
public struct RemoteObject: Equatable, Sendable {
    /// The provider-relative path. There is no directory model, per
    /// 8.1, so the path is the whole name.
    public let path: String
    public let sizeBytes: Int64
    /// The object's own modified time, or `nil` where the target does
    /// not report one. The sweep never deletes an object without it.
    public let modifiedAt: Date?

    public init(path: String, sizeBytes: Int64, modifiedAt: Date?) {
        self.path = path
        self.sizeBytes = sizeBytes
        self.modifiedAt = modifiedAt
    }

    /// What `list` answers for one prefix. The list is sorted, because 8.1 states a flat namespace
    /// and two callers compare two lists.
    public static func listing(_ objects: [RemoteObject], prefix: String) -> [RemoteObject] {
        objects.filter { $0.path.hasPrefix(prefix) }.sorted { $0.path < $1.path }
    }
}

/// What a space query answers, per SPEC 8.1 and 9.7.
public struct QuotaReading: Equatable, Sendable {
    public let usedBytes: Int64
    /// The limit, or `nil` where the target states a use with no
    /// limit.
    public let limitBytes: Int64?

    public init(usedBytes: Int64, limitBytes: Int64?) {
        self.usedBytes = usedBytes
        self.limitBytes = limitBytes
    }

    public var freeBytes: Int64? {
        limitBytes.map { max(0, $0 - usedBytes) }
    }
}

/// Whether a put is durable on the remote, per SPEC 8.5.
public enum PutConfirmation: Equatable, Sendable {
    /// The object is durable. The manifest-last rule of 5.8 may now
    /// count this blob, and proven coverage of 11.12 may read it.
    case confirmed
    /// The bytes left this device, and the remote has not reported
    /// the object durable yet. iCloud Drive behaves this way.
    case pending
}

/// The six operations every provider meets, per SPEC 8.1.
///
/// Paths are provider-relative and flat. There is no directory
/// model, no `move`, and no rename. The engine talks to this
/// protocol alone and never branches on the provider name.
///
/// `put` promises atomicity, per 8.2: a path holds either the old
/// content or the complete new content, and a reader never sees a
/// torn write. That promise is what lets the engine write
/// `writer.json` and `device.json` as ordinary puts.
///
/// Resumability is internal to `put` and never reaches the engine,
/// which retries a whole put.
public protocol BackupProvider: Sendable {

    /// Fixed for the life of the provider. `canQueryQuota` comes from
    /// the add-time permission check and rides the target descriptor.
    var capabilities: TargetCapabilities { get }

    /// No run calls this. The sweep and the scans do.
    func list(prefix: String) async throws(BackupProviderError) -> [RemoteObject]

    /// Enough of `list(prefix:)` to name every folder directly under
    /// `prefix`, with the files that sit in that folder. `prefix` ends
    /// with a separator. A target that pays a round trip for each
    /// folder leaves out what lies deeper.
    func listShallow(prefix: String) async throws(BackupProviderError) -> [RemoteObject]

    /// It always reads from a file, because a background URLSession
    /// uploads from a file alone. Inside the provider it is two
    /// phases: stage, then commit.
    func put(localFile: URL, path: String) async throws(BackupProviderError)

    /// Whether the object at `path` is durable on the remote.
    ///
    /// Throws `notFound` when the target holds no object there.
    func confirm(path: String) async throws(BackupProviderError) -> PutConfirmation

    func get(path: String, localFile: URL) async throws(BackupProviderError)

    /// Deletes a batch. A path that holds no object is not an error,
    /// because the delete has already got what it asked for.
    func delete(paths: [String]) async throws(BackupProviderError)

    /// Deletes every object under `prefix`, which ends with a
    /// separator. The namespace delete of 13.9 and 5.13 calls it.
    func deleteEverything(under prefix: String) async throws(BackupProviderError)

    /// The used bytes and the limit, or `nil` where this target does
    /// not answer a space query, per 9.7.
    func quota() async throws(BackupProviderError) -> QuotaReading?
}

extension BackupProvider {

    public func listShallow(
        prefix: String
    ) async throws(BackupProviderError) -> [RemoteObject] {
        try await list(prefix: prefix)
    }

    public func deleteEverything(under prefix: String) async throws(BackupProviderError) {
        let objects = try await list(prefix: prefix)
        try await delete(paths: objects.map(\.path))
    }
}
