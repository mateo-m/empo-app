/// The marks of one resolve, as a tree of folders.
///
/// The answer is the one `BackupSetRules.mark(_:covers:)` gives for
/// each mark in turn. Only two ASCII names meet in a dictionary,
/// because `caseInsensitiveCompare` follows no folding outside ASCII:
/// it finds "aＳ" equal to "ǎ", for example. A key would lose such a
/// file from the backup, so all other names go through the comparison.
struct BackupMarkIndex {

    private struct Folder {
        var marks: [String] = []
        var children: [Child] = []
        var nonASCIIChildren: [Child] = []
        var foldersByLowercasedASCII: [String: [Int]] = [:]
    }

    private struct Child {
        var name: String
        var folder: Int
    }

    /// The UTF-8 bytes, because `String` finds the composed and the
    /// decomposed form of a name equal.
    private struct Step: Hashable {
        var folder: Int
        var name: [UInt8]
    }

    private var folders = [Folder()]
    private let isSameName: (String, String) -> Bool

    init(
        _ marks: [String],
        isSameName: @escaping (String, String) -> Bool = BackupSetRules.isSameName
    ) {
        self.isSameName = isSameName
        var known: [Step: Int] = [:]
        for mark in marks {
            var current = 0
            for name in BackupSetRules.pathComponents(mark) {
                let step = Step(folder: current, name: Array(name.utf8))
                if let next = known[step] {
                    current = next
                    continue
                }
                let next = folders.count
                known[step] = next
                folders.append(Folder())
                add(Child(name: name, folder: next), to: current)
                current = next
            }
            if current != 0 { folders[current].marks.append(mark) }
        }
    }

    func covers(_ path: String) -> Bool {
        guard folders.count > 1 else { return false }
        var matches = [0]
        for name in BackupSetRules.pathComponents(path) {
            matches = matches.flatMap { children(of: folders[$0], named: name) }
            if matches.isEmpty { return false }
            if matches.contains(where: { !folders[$0].marks.isEmpty }) { return true }
        }
        return false
    }

    /// Each mark that covers the path, also those inside another one.
    func marks(covering path: String) -> [String] {
        guard folders.count > 1 else { return [] }
        var found: [String] = []
        var matches = [0]
        for name in BackupSetRules.pathComponents(path) where !matches.isEmpty {
            matches = matches.flatMap { children(of: folders[$0], named: name) }
            found += matches.flatMap { folders[$0].marks }
        }
        return found
    }

    private mutating func add(_ child: Child, to folder: Int) {
        folders[folder].children.append(child)
        if Self.isASCII(child.name) {
            folders[folder].foldersByLowercasedASCII[child.name.lowercased(), default: []]
                .append(child.folder)
        } else {
            folders[folder].nonASCIIChildren.append(child)
        }
    }

    private func children(of folder: Folder, named name: String) -> [Int] {
        let isASCII = Self.isASCII(name)
        let found = isASCII ? folder.foldersByLowercasedASCII[name.lowercased()] ?? [] : []
        let toCompare = isASCII ? folder.nonASCIIChildren : folder.children
        return found + toCompare.filter { isSameName($0.name, name) }.map(\.folder)
    }

    private static func isASCII(_ name: String) -> Bool {
        name.utf8.allSatisfy { $0 < 0x80 }
    }
}
