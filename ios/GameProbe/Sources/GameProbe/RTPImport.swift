// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Mateo M. Additional terms apply: see ADDITIONAL-TERMS.md.

import Foundation

/// Copies an RPG Maker RTP out of the official installer, or out of an
/// RTP folder from a Windows PC, without running anything from it.
public enum RTPImport {
    public enum Failure: Error, Equatable, Sendable {
        case notRPGMakerFiles
        /// The VX Ace installer keeps its files in `Setup-1.bin`, next
        /// to `Setup.exe`.
        case missingDataFile
        case damaged
    }

    /// The largest RTP, VX Ace, is about 200 MB. More comes only from a
    /// file that is not an RTP.
    public static let maximumSize = 1 << 30

    /// The RTPs of 2000 and 2003 are under 20 MB. Each of their files
    /// unpacks in memory, so this also keeps a hostile one small.
    static let maximumNsisSize = 1 << 26

    private static let languages: Set<String> = ["en", "english"]

    /// Files can put an empty folder or a file where a copy goes.
    public static func isCopy(of package: RTPPackage, at folder: URL) -> Bool {
        let media = FileManager.default.subdirectoryNames(at: folder)
            .filter { package.requiredFolders.contains($0.lowercased()) }
        return Set(media.map { $0.lowercased() }) == package.requiredFolders
            && media.allSatisfy { holdsFile(folder.appendingPathComponent($0, isDirectory: true)) }
    }

    private static func holdsFile(_ folder: URL) -> Bool {
        guard let enumerator = FileManager.default.enumerator(atPath: folder.path) else { return false }
        return enumerator.contains { path in
            guard let path = path as? String else { return false }
            return !folder.appendingPathComponent(path).isDirectory
        }
    }

    /// Reads the RTP in `source`, a folder or an installer, and writes
    /// its media folders into `destination`.
    public static func copy(from source: URL, to destination: URL) throws -> RTPPackage {
        guard source.isDirectory else { return try extract(installer: source, to: destination) }
        for folder in [source] + source.subdirectories {
            if let package = try copyRTPFolder(folder, to: destination) { return package }
        }
        var failure = Failure.notRPGMakerFiles
        for folder in [source] + source.subdirectories {
            for installer in folder.directoryEntries(matchingExtensions: ["exe"]) {
                do {
                    return try extract(installer: installer, to: destination)
                } catch let error as Failure where error == .notRPGMakerFiles {
                    continue
                } catch let error as Failure {
                    // A damaged installer stops after it wrote some files.
                    try? FileManager.default.removeItem(at: destination)
                    failure = error
                }
            }
        }
        throw failure
    }

    /// Returns nil when `folder` is not an RTP folder.
    private static func copyRTPFolder(_ folder: URL, to destination: URL) throws -> RTPPackage? {
        let children = Dictionary(
            folder.subdirectories.map { ($0.lastPathComponent.lowercased(), $0) },
            uniquingKeysWith: { a, _ in a })
        guard let package = package(in: folder, children: children) else { return nil }
        let files = try mediaFiles(in: package.folders.sorted().compactMap { children[$0] })
        for file in files {
            let target = destination.appendingPathComponent(file.path)
            try FileManager.default.createDirectory(
                at: target.deletingLastPathComponent(), withIntermediateDirectories: true)
            try FileManager.default.copyItem(at: file.url, to: target)
        }
        guard isCopy(of: package, at: destination) else {
            try? FileManager.default.removeItem(at: destination)
            return nil
        }
        return package
    }

    /// A game has the same media folders as an RTP, so a folder with the
    /// data of a game is not one.
    private static func package(in folder: URL, children: [String: URL]) -> RTPPackage? {
        let files = Set(
            folder.directoryEntries(matchingExtensions: ["ini", "ldb"]).map {
                $0.lastPathComponent.lowercased()
            })
        if let graphics = children["graphics"], children["audio"] != nil {
            guard children["data"] == nil, !files.contains("game.ini") else { return nil }
            return RTPPackage.detect(
                graphicsFolders: Set(graphics.subdirectories.map(\.lastPathComponent)))
        }
        return files.contains("rpg_rt.ldb") ? nil : RTPPackage.detect(folders: Set(children.keys))
    }

    /// The regular files in `sources`, with their paths from the parent
    /// of each source. A link can point anywhere on the device, so links
    /// are left out.
    private static func mediaFiles(in sources: [URL]) throws -> [(url: URL, path: String)] {
        let keys: Set<URLResourceKey> = [.isRegularFileKey, .isSymbolicLinkKey, .fileSizeKey]
        var files: [(url: URL, path: String)] = []
        var total = 0
        for source in sources {
            // The URL walk on Linux ignores `producesRelativePathURLs`.
            guard let enumerator = FileManager.default.enumerator(atPath: source.path) else { continue }
            for case let path as String in enumerator {
                if (path as NSString).lastPathComponent.hasPrefix(".") {
                    enumerator.skipDescendants()
                    continue
                }
                let file = source.appendingPathComponent(path)
                let values = try file.resourceValues(forKeys: keys)
                guard values.isRegularFile == true, values.isSymbolicLink != true else { continue }
                total += values.fileSize ?? 0
                guard total <= maximumSize else { throw Failure.notRPGMakerFiles }
                files.append((file, source.lastPathComponent + "/" + path))
            }
        }
        return files
    }

    private static func extract(installer: URL, to destination: URL) throws -> RTPPackage {
        let archive: InnoSetupArchive
        do {
            archive = try InnoSetupArchive(contentsOf: installer)
        } catch InnoSetupArchive.Failure.missingDataFile {
            throw Failure.missingDataFile
        } catch InnoSetupArchive.Failure.damaged {
            throw Failure.damaged
        } catch is InnoSetupArchive.Failure {
            return try extract(nsisInstaller: installer, to: destination)
        }

        var byPath: [String: (file: InnoSetupArchive.File, parts: [String])] = [:]
        for file in archive.files {
            guard let parts = mediaPath(file.path) else { continue }
            let key = parts.joined(separator: "/").lowercased()
            if let existing = byPath[key], prefersLanguage(of: existing.file) || !prefersLanguage(of: file) {
                continue
            }
            byPath[key] = (file, parts)
        }
        let graphicsFolders = byPath.values.compactMap { entry in
            entry.parts.count > 2 && entry.parts[0].lowercased() == "graphics" ? entry.parts[1] : nil
        }
        guard byPath.values.contains(where: { $0.parts[0].lowercased() == "audio" }),
            let package = RTPPackage.detect(graphicsFolders: Set(graphicsFolders))
        else { throw Failure.notRPGMakerFiles }
        guard archive.unpackedSize(of: byPath.values.map(\.file)) <= maximumSize else {
            throw Failure.notRPGMakerFiles
        }

        let targets = byPath.values.map { entry in
            (file: entry.file, destination: entry.parts.reduce(destination) { $0.appendingPathComponent($1) })
        }
        do {
            try archive.extract(targets)
        } catch is InnoSetupArchive.Failure {
            throw Failure.damaged
        }
        return package
    }

    /// The installers of the 2000 and 2003 RTPs.
    private static func extract(nsisInstaller: URL, to destination: URL) throws -> RTPPackage {
        do {
            let archive = try NsisArchive(contentsOf: nsisInstaller)
            let isGame = archive.files.contains { $0.path.map { $0.lowercased() } == ["rpg_rt.ldb"] }
            guard !isGame,
                let package = RTPPackage.detect(
                    folders: Set(archive.files.compactMap { $0.path.count == 2 ? $0.path[0] : nil }))
            else { throw Failure.notRPGMakerFiles }
            var remaining = maximumNsisSize
            for file in archive.files
            where file.path.count == 2 && package.folders.contains(file.path[0].lowercased()) {
                let contents = try archive.contents(of: file, limit: remaining)
                remaining -= contents.count
                let folder = destination.appendingPathComponent(file.path[0], isDirectory: true)
                try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
                try contents.write(to: folder.appendingPathComponent(file.path[1]))
            }
            return package
        } catch InnoSetupArchive.Failure.damaged {
            throw Failure.damaged
        } catch is InnoSetupArchive.Failure {
            throw Failure.notRPGMakerFiles
        }
    }

    /// The parts of an `{app}/Audio/…`, `{app}/Graphics/…` or
    /// `{app}/Fonts/…` path. A part such as `..` comes only from a hostile
    /// installer, so the file is left out.
    static func mediaPath(_ path: String) -> [String]? {
        let parts = path.split(separator: "/", omittingEmptySubsequences: false).map(String.init)
        guard parts.count > 2, parts[0].lowercased() == "{app}",
            ["audio", "graphics", "fonts"].contains(parts[1].lowercased()),
            parts.dropFirst().allSatisfy({ !$0.isEmpty && $0 != "." && $0 != ".." })
        else { return nil }
        return Array(parts.dropFirst())
    }

    private static func prefersLanguage(of file: InnoSetupArchive.File) -> Bool {
        file.languages.isEmpty || file.languages.contains { languages.contains($0.lowercased()) }
    }

}

extension URL {
    fileprivate var isDirectory: Bool {
        var isDirectory: ObjCBool = false
        return FileManager.default.fileExists(atPath: path, isDirectory: &isDirectory)
            && isDirectory.boolValue
    }

    /// Leaves out links, which can point anywhere on the device.
    fileprivate var subdirectories: [URL] {
        FileManager.default.subdirectoryNames(at: self).filter { !$0.hasPrefix(".") }.sorted()
            .map { appendingPathComponent($0, isDirectory: true) }
            .filter { (try? $0.resourceValues(forKeys: [.isSymbolicLinkKey]).isSymbolicLink) != true }
    }
}
