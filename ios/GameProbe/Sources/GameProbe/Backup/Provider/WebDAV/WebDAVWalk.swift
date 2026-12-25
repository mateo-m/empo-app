import Foundation

/// The listing walk of SPEC 9.5: the collection to ask next, and the
/// objects the answers held.
///
/// `Depth: infinity` would read a whole tree in one call, and
/// Nextcloud refuses it, so the walk asks one collection at a time
/// with `Depth: 1`. Each collection is a round trip.
public struct WebDAVWalk: Sendable {

    private let server: WebDAVServer
    private let prefix: String
    private let start: String
    private let namesFoldersOnly: Bool

    private var left: [String]
    private var seen: Set<String> = []
    private var found: [RemoteObject] = []

    /// `namesFoldersOnly` is the walk of `listShallow`. It goes no
    /// deeper into a folder that holds a file of its own.
    public init(server: WebDAVServer, prefix: String, namesFoldersOnly: Bool = false) {
        self.server = server
        self.prefix = prefix
        self.start = WebDAV.collectionPath(ofPrefix: prefix)
        self.namesFoldersOnly = namesFoldersOnly
        self.left = [start]
    }

    public var objects: [RemoteObject] {
        found.sorted { $0.path < $1.path }
    }

    public mutating func nextCollection() -> String? {
        while let collection = left.popLast() {
            if seen.insert(collection).inserted { return collection }
        }
        return nil
    }

    /// Throws `offline` where the answer stops before its end.
    /// `URLSession` reports no error for a connection that drops in the
    /// middle of a body, and the sweep would delete the blobs of each
    /// manifest that the lost part named.
    public mutating func read(
        _ body: Data, of collection: String
    ) throws(BackupProviderError) {
        let xml = String(data: body, encoding: .utf8) ?? ""
        guard !DAVXML.blocks("multistatus", in: xml).isEmpty else { throw .offline }
        let entries = WebDAV.entries(fromBody: body)
        let objects = server.objects(fromEntries: entries)
            .filter { $0.path.hasPrefix(prefix) }
        found += objects
        if namesFoldersOnly, collection != start, !objects.isEmpty { return }
        left += server.collections(fromEntries: entries, under: collection)
            .filter { $0.hasPrefix(prefix) || prefix.hasPrefix($0) }
    }
}
