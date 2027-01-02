import Foundation

/// What the resolver needs to answer "which files are in this game's
/// backup set right now", per SPEC 3.
///
/// Every path in this request is relative to the game's container and
/// uses `/` as the separator.
public struct GameBackupSetRequest: Sendable {

    /// `Documents/Games/<folderName>/`.
    public var containerURL: URL
    public var mode: BackupMode
    /// The shared data directory the game resolved to, per 4.5.
    public var sharedDataDirectory: URL?
    /// `Documents/`, so the header records the shared path the way
    /// 4.5 wants it: relative to `Documents/`, because the absolute
    /// path holds an app-container id no second device can rebuild.
    /// Without it the header falls back to the absolute path.
    public var documentsRoot: URL?
    /// The Rescued Saves buckets that match this game, per 4.5,
    /// keyed by bucket name.
    public var rescuedSavesBuckets: [String: URL]
    /// The marks of 3.6, from `EmpoState/backup.json`.
    public var manualMarks: [String]
    /// The paths the runtime watch joined in this app launch.
    ///
    /// A join has no store of its own. A backup run adds the joins
    /// that the last manifest of its target labels, so a join stays
    /// after a relaunch. Other callers see only this launch's joins.
    public var runtimeWatchPaths: [String]

    public init(
        containerURL: URL,
        mode: BackupMode,
        sharedDataDirectory: URL? = nil,
        documentsRoot: URL? = nil,
        rescuedSavesBuckets: [String: URL] = [:],
        manualMarks: [String] = [],
        runtimeWatchPaths: [String] = []
    ) {
        self.containerURL = containerURL
        self.mode = mode
        self.sharedDataDirectory = sharedDataDirectory
        self.documentsRoot = documentsRoot
        self.rescuedSavesBuckets = rescuedSavesBuckets
        self.manualMarks = manualMarks
        self.runtimeWatchPaths = runtimeWatchPaths
    }
}

/// What the library-wide stream of SPEC 5.3 needs. It belongs to no
/// game, so it has its own request.
public struct LibraryBackupSetRequest: Sendable {

    /// `Documents/Profiles/`, the layout profiles of 3.1.
    public var profilesDirectory: URL?
    /// The UserDefaults export of 3.1. Section 10 fixes which keys
    /// are portable, and ticket 015 writes the file. The resolver
    /// only puts the file that is there into the stream.
    public var userDefaultsExportFile: URL?
    /// The Rescued Saves buckets that match no installed game, per
    /// 3.1 and 4.5, keyed by bucket name.
    public var rescuedSavesBuckets: [String: URL]

    public init(
        profilesDirectory: URL? = nil,
        userDefaultsExportFile: URL? = nil,
        rescuedSavesBuckets: [String: URL] = [:]
    ) {
        self.profilesDirectory = profilesDirectory
        self.userDefaultsExportFile = userDefaultsExportFile
        self.rescuedSavesBuckets = rescuedSavesBuckets
    }
}

/// Which files are in a game's backup set right now, per SPEC 3.
///
/// The resolver reads the filesystem and decides nothing else. It
/// never writes, and it never deletes: the classifier decides no
/// delete, per invariant 3, and ticket 014 owns the restore rules.
public enum BackupSetResolver {

    // MARK: - One game

    public static func resolve(
        _ request: GameBackupSetRequest, fm: FileManager = .default
    ) -> GameBackupSet {
        let tree = walk(under: request.containerURL, fm: fm)
        let container = containerMembers(request, files: tree.files, fm: fm)
        var members = container

        if let shared = request.sharedDataDirectory {
            members += files(under: shared, fm: fm).map {
                BackupSetMember(
                    root: .sharedData,
                    path: $0.path,
                    size: $0.size,
                    modifiedAt: $0.modifiedAt)
            }
        }

        for name in request.rescuedSavesBuckets.keys.sorted() {
            guard let bucket = request.rescuedSavesBuckets[name],
                !RescuedSaves.isExcludedFromBackup(bucket: bucket, fm: fm)
            else { continue }
            members += files(under: bucket, fm: fm).map {
                BackupSetMember(
                    root: .rescuedSaves,
                    path: "\(name)/\($0.path)",
                    size: $0.size,
                    modifiedAt: $0.modifiedAt)
            }
        }

        return GameBackupSet(
            mode: request.mode,
            members: sorted(members),
            sharedDataDirectory: recordedSharedPath(request),
            rescuedSavesBuckets: request.rescuedSavesBuckets.keys.sorted(),
            emptyDirectories: request.mode == .full
                ? emptyDirectories(tree.directories, members: container) : [])
    }

    /// The stream that belongs to no game, per 5.3.
    public static func resolveLibraryStream(
        _ request: LibraryBackupSetRequest, fm: FileManager = .default
    ) -> GameBackupSet {
        var members: [BackupSetMember] = []

        if let profiles = request.profilesDirectory {
            members += files(under: profiles, fm: fm)
                .filter { !BackupSetRules.carriesDisplacedMarker($0.path) }
                .map {
                    BackupSetMember(
                        root: .preferences,
                        path: PreferencesMemberPath.profile(path: $0.path).path,
                        size: $0.size,
                        modifiedAt: $0.modifiedAt)
                }
        }

        if let export = request.userDefaultsExportFile, let stamp = stamp(of: export, fm: fm) {
            members.append(
                BackupSetMember(
                    root: .preferences,
                    path: PreferencesMemberPath.userDefaultsExport.path,
                    size: stamp.size,
                    modifiedAt: stamp.modifiedAt))
        }

        var buckets: [String] = []
        for name in request.rescuedSavesBuckets.keys.sorted() {
            guard let bucket = request.rescuedSavesBuckets[name],
                !RescuedSaves.isExcludedFromBackup(bucket: bucket, fm: fm)
            else { continue }
            buckets.append(name)
            members += files(under: bucket, fm: fm).map {
                BackupSetMember(
                    root: .preferences,
                    path: PreferencesMemberPath.rescuedSavesBucket(name: name, path: $0.path).path,
                    size: $0.size,
                    modifiedAt: $0.modifiedAt)
            }
        }

        return GameBackupSet(mode: .slim, members: sorted(members), rescuedSavesBuckets: buckets)
    }

    /// The shared data directory as the manifest header records it,
    /// per 4.5.
    private static func recordedSharedPath(_ request: GameBackupSetRequest) -> String? {
        guard let shared = request.sharedDataDirectory else { return nil }
        guard let documents = request.documentsRoot else { return shared.path }
        return ExternalMembers.recordedPath(of: shared, documentsRoot: documents)
    }

    // MARK: - The container

    private static func containerMembers(
        _ request: GameBackupSetRequest, files: [WalkedFile], fm: FileManager
    ) -> [BackupSetMember] {
        let classifierPaths = classifierMatches(containerURL: request.containerURL, fm: fm)
        let manualMarks = BackupMarkIndex(request.manualMarks)
        let runtimeWatch = BackupMarkIndex(request.runtimeWatchPaths)

        return files.compactMap { file in
            guard !BackupSetRules.isAlwaysOut(containerRelativePath: file.path) else {
                return nil
            }
            let source = detectionSource(
                of: file.path,
                manualMarks: manualMarks,
                runtimeWatch: runtimeWatch,
                classifierPaths: classifierPaths)

            if request.mode == .full {
                // The whole tree, per 3.3. The label still rides
                // along where a source found the file, because 7.2
                // reads it to tell a partial save from a partial
                // log.
                return BackupSetMember(
                    root: .container,
                    path: file.path,
                    size: file.size,
                    modifiedAt: file.modifiedAt,
                    detectionSource: source)
            }

            // Slim mode, per 3.4: the sources, the marks, and the
            // always-in list of 3.1.
            guard
                source != nil
                    || BackupSetRules.isAlwaysIn(containerRelativePath: file.path)
            else { return nil }
            return BackupSetMember(
                root: .container,
                path: file.path,
                size: file.size,
                modifiedAt: file.modifiedAt,
                detectionSource: source)
        }
    }

    /// Which source found a path, per 3.6.
    ///
    /// A path may carry more than one signal. A mark wins, because
    /// the user said so out loud, and a watched write beats a
    /// classifier guess for the same reason. The three labels are
    /// equal to 7.2, which asks only whether the entry is a save
    /// member, so the order is about what the UI shows.
    private static func detectionSource(
        of path: String, manualMarks: BackupMarkIndex, runtimeWatch: BackupMarkIndex,
        classifierPaths: Set<String>
    ) -> DetectionSource? {
        if manualMarks.covers(path) { return .manualMark }
        if runtimeWatch.covers(path) { return .runtimeWatch }
        if classifierPaths.contains(path) { return .classifier }
        return nil
    }

    /// The container-relative paths the classifier matches.
    ///
    /// `PortableGameSaves` names the entries at the game root, a
    /// mix of files and directories, so a directory expands into its
    /// files here.
    public static func classifierMatches(
        containerURL: URL, fm: FileManager = .default
    ) -> Set<String> {
        let gameRoot = containerURL.appendingPathComponent(
            BackupSetRules.gameDirectoryName, isDirectory: true)
        var paths: Set<String> = []

        for name in PortableGameSaves.entryNames(atGameRoot: gameRoot, fm: fm) {
            let url = gameRoot.appendingPathComponent(name)
            var isDirectory: ObjCBool = false
            guard fm.fileExists(atPath: url.path, isDirectory: &isDirectory) else { continue }
            let prefix = "\(BackupSetRules.gameDirectoryName)/\(name)"
            if isDirectory.boolValue {
                for file in files(under: url, fm: fm) {
                    paths.insert("\(prefix)/\(file.path)")
                }
            } else {
                paths.insert(prefix)
            }
        }
        return paths
    }

    // MARK: - The walk

    /// One file the walk found, with its path relative to the root
    /// the walk started from.
    public struct WalkedFile: Equatable, Sendable {
        public var path: String
        public var size: Int64
        public var modifiedAt: Date

        public init(path: String, size: Int64, modifiedAt: Date) {
            self.path = path
            self.size = size
            self.modifiedAt = modifiedAt
        }
    }

    /// Every regular file under `root`, sorted by path.
    ///
    /// Symbolic links are skipped. A link out of the tree would put
    /// a file in the set under a path a restore cannot rebuild, and
    /// a link inside the tree would upload its target twice.
    public static func files(under root: URL, fm: FileManager = .default) -> [WalkedFile] {
        walk(under: root, fm: fm).files
    }

    /// The bytes of a file, or of all files in a directory.
    public static func size(of url: URL) -> Int64 {
        let values = try? url.resourceValues(forKeys: [.isDirectoryKey, .fileSizeKey])
        guard values?.isDirectory == true else { return Int64(values?.fileSize ?? 0) }
        return files(under: url).reduce(0) { $0 + $1.size }
    }

    private struct WalkedTree {
        var files: [WalkedFile] = []
        var directories: [String] = []
    }

    private static func walk(under root: URL, fm: FileManager) -> WalkedTree {
        guard
            let enumerator = fm.enumerator(
                at: root,
                includingPropertiesForKeys: [
                    .isRegularFileKey, .isDirectoryKey, .isSymbolicLinkKey, .fileSizeKey,
                    .contentModificationDateKey,
                ],
                options: [])
        else { return WalkedTree() }

        let base = root.standardizedFileURL.path
        var tree = WalkedTree()
        while let next = enumerator.nextObject() {
            guard let url = next as? URL,
                let relative = relativePath(of: url, underBase: base)
            else { continue }
            if let stamp = stamp(of: url, fm: fm) {
                tree.files.append(
                    WalkedFile(path: relative, size: stamp.size, modifiedAt: stamp.modifiedAt))
            } else if let values = try? url.resourceValues(forKeys: [.isDirectoryKey, .isSymbolicLinkKey]),
                values.isDirectory == true, values.isSymbolicLink != true
            {
                tree.directories.append(relative)
            }
        }
        tree.files.sort { $0.path < $1.path }
        return tree
    }

    /// The folders that hold no member and no other folder of this
    /// list, so that a restore can make them. A folder the rules of
    /// 3.2 leave out stays out.
    private static func emptyDirectories(
        _ directories: [String], members: [BackupSetMember]
    ) -> [String] {
        let kept = directories.filter { !BackupSetRules.isAlwaysOut(containerRelativePath: $0) }
        let holdsSomething = RelativePath.parentFolders(of: members.map(\.path) + kept)
        return kept.filter { !holdsSomething.contains($0) }.sorted()
    }

    /// The size and the modified time of a regular file, or `nil`
    /// when the URL is not one.
    public static func stamp(of url: URL, fm: FileManager = .default) -> FileStamp? {
        guard
            let values = try? url.resourceValues(forKeys: [
                .isRegularFileKey, .isSymbolicLinkKey, .fileSizeKey,
                .contentModificationDateKey,
            ]),
            values.isRegularFile == true,
            values.isSymbolicLink != true
        else { return nil }
        return FileStamp(
            size: Int64(values.fileSize ?? 0),
            modifiedAt: values.contentModificationDate ?? Date(timeIntervalSince1970: 0))
    }

    private static func relativePath(of url: URL, underBase base: String) -> String? {
        let full = url.standardizedFileURL.path
        guard full.hasPrefix(base + "/") else { return nil }
        return String(full.dropFirst(base.count + 1))
    }

    private static func sorted(_ members: [BackupSetMember]) -> [BackupSetMember] {
        members.sorted {
            $0.root == $1.root ? $0.path < $1.path : $0.root.rawValue < $1.root.rawValue
        }
    }
}
