import Foundation
import XCTest

@testable import GameProbe

/// The listing walk of SPEC 9.5, asked by the scan that names the
/// devices of a target.
final class WebDAVWalkTests: XCTestCase {

    private var tempRoot: URL!
    private var files: FakeBackupTarget!

    private let descriptor = TargetDescriptor(
        id: "t1", provider: .webdav, label: "Server", root: "")

    override func setUpWithError() throws {
        try super.setUpWithError()
        tempRoot = FileManager.default.temporaryDirectory
            .appendingPathComponent("WebDAVWalkTests-\(UUID().uuidString)", isDirectory: true)
        files = FakeBackupTarget(directory: tempRoot, clock: FakeBackupClock())
    }

    override func tearDown() {
        try? FileManager.default.removeItem(at: tempRoot)
        super.tearDown()
    }

    private func paths(_ id: String) -> BackupNamespacePaths {
        BackupNamespacePaths(root: descriptor.root, namespaceId: id)
    }

    private func seedDevice(_ id: String, games: Int) throws {
        let record = DeviceRecord(deviceId: "d-\(id)", model: "iPad", name: id, lastWriteAt: Date())
        try files.seed(path: paths(id).deviceFile, contents: try record.jsonData())
        for game in 0..<games {
            let manifest = SnapshotManifest(mode: .slim, containerFolderName: "Game \(game)")
            try files.seed(
                path: paths(id).manifestPath(
                    stream: .game(key: manifest.gameKey),
                    snapshotId: BackupKeys.snapshotId(date: Date(), suffix: "0a1b2c")),
                contents: try manifest.compressedData())
            let hash = ContentHash.hex(ofUTF8: "\(id) \(game)")
            try files.seed(
                path: paths(id).blobPath(hash: hash, fanOutWidth: 2), contents: Data("save".utf8))
        }
    }

    private func makeFolder(_ path: String) throws {
        try FileManager.default.createDirectory(
            at: files.fileURL(forPath: path), withIntermediateDirectories: true)
    }

    private func scan(_ target: FakeWebDAVTarget) -> RestoreScan {
        RestoreScan(provider: target, descriptor: descriptor)
    }

    func testTheDoorOfOneGameAsksAsOftenForAnyLibrarySize() async throws {
        let door = BackupStream.game(key: BackupKeys.gameKey(containerFolderName: "Game 0"))
        var asked: [[String]] = []
        for games in [2, 40] {
            try seedDevice("ns1", games: games)
            try seedDevice("ns2", games: games)
            let target = FakeWebDAVTarget(files: files)
            let rows = try await scan(target).rows(of: door)
            XCTAssertEqual(Set(rows.map(\.namespaceId)), ["ns1", "ns2"])
            asked.append(await target.asked)
        }
        // `devices`, each device, and the one game of each device.
        XCTAssertEqual(asked[0].count, 5)
        XCTAssertEqual(asked[0].count, asked[1].count, "\(asked[1])")
    }

    func testTheDeviceListLeavesTheBlobFoldersToTheSize() async throws {
        try seedDevice("ns1", games: 40)
        // No file of its own, so the shallow listing goes deeper into it.
        try files.seed(
            path: paths("deep").blobPath(hash: "abcdef", fanOutWidth: 2), contents: Data("save".utf8))
        let target = FakeWebDAVTarget(files: files)

        let rows = try await scan(target).namespaceRows(thisNamespaceId: "ns1", thisDeviceId: nil)

        let asked = await target.asked
        let blobs = paths("ns1").blobsPrefix
        XCTAssertFalse(asked.contains { $0.hasPrefix(blobs) }, "\(asked)")
        let whole = try await RestoreScan(provider: files, descriptor: descriptor)
            .namespaceRows(thisNamespaceId: "ns1", thisDeviceId: nil)
        XCTAssertEqual(rows.map(\.totalBytes), [nil, nil])
        XCTAssertEqual(rows.map(\.snapshotCount), [0, 40])

        var filled = rows
        for index in filled.indices {
            filled[index].totalBytes = try await scan(target)
                .totalBytes(ofNamespace: filled[index].namespaceId)
        }
        XCTAssertEqual(filled, whole)
    }

    func testTheShallowListingNamesTheDevicesOfTheFullListing() async throws {
        try seedDevice("ns1", games: 3)
        try seedDevice("Téléphone de Zoë", games: 1)
        try seedDevice("50%20 off & more", games: 1)
        // No file of its own, only one deep inside it.
        let deep = paths("deep").blobPath(hash: "abcdef", fanOutWidth: 2)
        try files.seed(path: deep, contents: Data("save".utf8))
        // A Mac that opens the folder in Finder leaves this one.
        let loose = paths("").devicesPrefix + "/.DS_Store"
        try files.seed(path: loose, contents: Data("finder".utf8))
        try makeFolder(paths("empty").blobsPrefix + "/ab")
        try files.seed(
            path: WebDAV.temporaryPath(for: paths("staged").deviceFile, stagingID: UUID()),
            contents: Data("half".utf8))

        let prefix = paths("").devicesPrefix + "/"
        let expected = [".DS_Store", "50%20 off & more", "Téléphone de Zoë", "deep", "ns1"].sorted()
        for shape in FakeWebDAVTarget.HrefShape.allCases {
            let target = FakeWebDAVTarget(files: files, shape: shape)
            let full = try await target.list(prefix: prefix)
            let shallow = try await target.listShallow(prefix: prefix)
            let ids = try await scan(target).namespaceIds()

            XCTAssertEqual(ids, expected, "\(shape)")
            XCTAssertEqual(
                Set(full.compactMap { $0.path.dropFirst(prefix.count).split(separator: "/").first }),
                Set(expected.map { $0[...] }), "\(shape)")
            XCTAssertTrue(shallow.allSatisfy(full.contains), "\(shape)")
            XCTAssertTrue(shallow.contains { $0.path == paths("ns1").deviceFile }, "\(shape)")
            XCTAssertTrue(full.contains { $0.path == deep }, "\(shape)")
        }
    }

    func testATargetWithNoDeviceNamesNone() async throws {
        let missing = try await scan(FakeWebDAVTarget(files: files)).namespaceIds()
        XCTAssertEqual(missing, [])

        try makeFolder(paths("").devicesPrefix)
        let empty = try await scan(FakeWebDAVTarget(files: files)).namespaceIds()
        XCTAssertEqual(empty, [])
    }

    func testAFolderThatDoesNotAnswerIsAnErrorAndNotAnEmptyList() async throws {
        try seedDevice("ns1", games: 1)
        try seedDevice("ns2", games: 1)
        for folder in [paths("").devicesPrefix, paths("ns1").namespacePrefix, paths("ns2").namespacePrefix] {
            let target = FakeWebDAVTarget(files: files, offlineAt: folder)
            do {
                let ids = try await scan(target).namespaceIds()
                XCTFail("\(folder) did not answer, and the scan named \(ids)")
            } catch {
                XCTAssertEqual(error as? BackupProviderError, .offline)
            }
        }
    }

    func testAnAnswerCutShortIsAnErrorForEveryListing() async throws {
        try seedDevice("ns1", games: 2)
        let devices = paths("").devicesPrefix
        for folder in [devices, paths("ns1").namespacePrefix] {
            let target = FakeWebDAVTarget(files: files, cutAt: folder)
            do {
                let ids = try await scan(target).namespaceIds()
                XCTFail("\(folder) was cut short, and the scan named \(ids)")
            } catch {
                XCTAssertEqual(error as? BackupProviderError, .offline)
            }
            do {
                let objects = try await target.list(prefix: devices + "/")
                XCTFail("\(folder) was cut short, and the listing held \(objects.count) objects")
            } catch {
                XCTAssertEqual(error, .offline)
            }
        }
    }
}

/// A WebDAV server over the folder of a `FakeBackupTarget`. It walks
/// as `WebDAVTarget` in the app does, and it records each collection
/// it was asked for.
private actor FakeWebDAVTarget: BackupProvider {

    enum HrefShape: CaseIterable {
        case path, pathWithNoSlash, wholeURL, wholeURLWithNoSlash

        var isWholeURL: Bool { self == .wholeURL || self == .wholeURLWithNoSlash }
        var endsAFolderWithASlash: Bool { self == .path || self == .wholeURL }
    }

    nonisolated let capabilities = WebDAV.capabilities(answersQuota: false)
    private let files: FakeBackupTarget
    private let shape: HrefShape
    private let offlineAt: String?
    private let cutAt: String?
    private let server = WebDAVServer(
        address: URL(string: "https://cloud.example.com/dav/alice%20b")!, username: "alice")
    private(set) var asked: [String] = []

    init(files: FakeBackupTarget, shape: HrefShape = .path, offlineAt: String? = nil, cutAt: String? = nil) {
        self.files = files
        self.shape = shape
        self.offlineAt = offlineAt
        self.cutAt = cutAt
    }

    func list(prefix: String) async throws(BackupProviderError) -> [RemoteObject] {
        try walk(WebDAVWalk(server: server, prefix: prefix))
    }

    func listShallow(prefix: String) async throws(BackupProviderError) -> [RemoteObject] {
        try walk(WebDAVWalk(server: server, prefix: prefix, namesFoldersOnly: true))
    }

    private func walk(_ start: WebDAVWalk) throws(BackupProviderError) -> [RemoteObject] {
        var walk = start
        while let collection = walk.nextCollection() {
            asked.append(collection)
            if collection == offlineAt { throw .offline }
            guard let body = answer(for: collection) else { continue }
            try walk.read(collection == cutAt ? body.prefix(body.count / 2) : body, of: collection)
        }
        return walk.objects
    }

    /// The folder itself and what sits in it, or `nil` for a 404.
    private func answer(for collection: String) -> Data? {
        let folder = files.fileURL(forPath: collection)
        guard let names = try? FileManager.default.contentsOfDirectory(atPath: folder.path) else {
            return nil
        }
        let entries =
            [entry(collection, isFolder: true)]
            + names.sorted().map { name in
                var isFolder: ObjCBool = false
                _ = FileManager.default.fileExists(
                    atPath: folder.appendingPathComponent(name).path, isDirectory: &isFolder)
                let path = folder.appendingPathComponent(name).path
                let size = try? FileManager.default.attributesOfItem(atPath: path)[.size] as? Int
                return entry(collection + "/" + name, isFolder: isFolder.boolValue, size: size ?? 0)
            }
        return Data("<d:multistatus xmlns:d=\"DAV:\">\(entries.joined())</d:multistatus>".utf8)
    }

    private func entry(_ path: String, isFolder: Bool, size: Int = 0) -> String {
        let href =
            (shape.isWholeURL ? "https://cloud.example.com" : "") + server.absolutePath(path)
            + (isFolder && shape.endsAFolderWithASlash ? "/" : "")
        return """
            <d:response><d:href>\(href.replacingOccurrences(of: "&", with: "&amp;"))</d:href>\
            <d:propstat><d:prop><d:resourcetype>\(isFolder ? "<d:collection/>" : "")</d:resourcetype>\
            <d:getcontentlength>\(size)</d:getcontentlength></d:prop><d:status>HTTP/1.1 200 OK</d:status></d:propstat></d:response>
            """
    }

    func get(path: String, localFile: URL) async throws(BackupProviderError) {
        try await files.get(path: path, localFile: localFile)
    }

    func put(localFile: URL, path: String) async throws(BackupProviderError) {
        try await files.put(localFile: localFile, path: path)
    }

    func confirm(path: String) async throws(BackupProviderError) -> PutConfirmation {
        try await files.confirm(path: path)
    }

    func delete(paths: [String]) async throws(BackupProviderError) {
        try await files.delete(paths: paths)
    }

    func quota() async throws(BackupProviderError) -> QuotaReading? { nil }
}
