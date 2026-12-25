// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Mateo M. Additional terms apply: see ADDITIONAL-TERMS.md.

import Foundation

/// A name in a folder. The folder listing also holds the type, so a walk of a large tree asks the
/// file system about each folder and not about each file. `FileManager` asks about each file.
struct FolderEntry: Equatable {
    let name: String
    /// False for a link to a folder.
    let isFolder: Bool

    /// The entries in the order of the file system, with the hidden ones. A missing or unreadable
    /// folder reads as empty.
    static func list(_ folder: String) -> [FolderEntry] {
        guard let stream = opendir(folder) else { return [] }
        defer { closedir(stream) }
        var entries: [FolderEntry] = []
        while let entry = readdir(stream) {
            // The `&` reads the name in place. The record can be shorter than `dirent`, so a copy of
            // `d_name` can read past its end.
            let name = withUnsafePointer(to: &entry.pointee.d_name) {
                String(cString: UnsafeRawPointer($0).assumingMemoryBound(to: CChar.self))
            }
            if name == "." || name == ".." { continue }
            entries.append(
                FolderEntry(
                    name: name,
                    isFolder: isFolder(type: Int32(entry.pointee.d_type), path: "\(folder)/\(name)")))
        }
        return entries
    }

    /// Some file systems do not put the type in the listing.
    static func isFolder(type: Int32, path: @autoclosure () -> String) -> Bool {
        guard type == Int32(DT_UNKNOWN) else { return type == Int32(DT_DIR) }
        var info = stat()
        return lstat(path(), &info) == 0 && info.st_mode & S_IFMT == S_IFDIR
    }
}
