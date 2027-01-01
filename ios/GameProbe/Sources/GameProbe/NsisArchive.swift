// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Mateo M. Additional terms apply: see ADDITIONAL-TERMS.md.

import Foundation

/// Reads the files of an NSIS 2 installer without running anything from
/// it. It knows only the form that the RPG Maker 2000 and 2003 RTPs have:
/// each file has its own LZMA stream, and a name has one byte for each
/// character. The layout comes from `Source/exehead` of NSIS 2.46.
struct NsisArchive {
    struct File {
        /// The folder inside the install folder, and the name.
        let path: [String]
        fileprivate let offset: Int
    }

    private typealias Failure = InnoSetupArchive.Failure

    private static let signature = Data([0xEF, 0xBE, 0xAD, 0xDE]) + Data("NullsoftInst".utf8)
    /// NSIS puts its header on a multiple of this. An uninstaller inside
    /// the installer has a header too, but not on one.
    private static let alignment = 512
    private static let maximumHeaderSize = 1 << 24
    /// The RTPs have fewer than 1,000 files. Entries can share one name, so
    /// a small header can ask for gigabytes of names.
    private static let maximumFileCount = 10_000
    /// The longest path that Windows takes.
    private static let maximumPathLength = 260

    private enum Opcode {
        static let createFolder: UInt32 = 11
        static let extractFile: UInt32 = 20
    }

    let files: [File]
    private let installer: Data
    private let filesStart: Int

    init(contentsOf url: URL) throws {
        let installer = try Data(contentsOf: url, options: .alwaysMapped)
        guard
            let start = stride(from: 0, to: installer.count, by: Self.alignment).first(where: {
                installer.dropFirst($0 + 4).starts(with: Self.signature)
            })
        else { throw Failure.notAnInstaller }
        let (header, headerEnd) = try Self.readBlock(
            installer, at: start + 28, limit: Self.maximumHeaderSize)

        var reader = InnoByteReader(header)
        try reader.skip(4)
        var sections: [(offset: Int, count: Int)] = []
        for _ in 0..<8 { sections.append((Int(try reader.u32()), Int(try reader.u32()))) }
        let (entries, strings) = (sections[2], sections[3])

        var files: [File] = []
        var folder: [String]?
        reader.position = entries.offset
        for _ in 0..<entries.count {
            let opcode = try reader.u32()
            var parameters: [Int] = []
            for _ in 0..<6 { parameters.append(Int(try reader.u32())) }
            if opcode == Opcode.createFolder, parameters[1] != 0 {
                folder = try Self.readPath(header, at: strings.offset + parameters[0])
            } else if opcode == Opcode.extractFile, let folder,
                let name = try Self.readPath(header, at: strings.offset + parameters[1])
            {
                guard files.count < Self.maximumFileCount else {
                    throw Failure.unsupportedVersion("file count")
                }
                files.append(File(path: folder + name, offset: parameters[2]))
            }
        }
        self.files = files
        self.installer = installer
        filesStart = headerEnd
    }

    func contents(of file: File, limit: Int) throws -> Data {
        try Self.readBlock(installer, at: filesStart + file.offset, limit: limit).data
    }

    /// The top bit of the length says that the block is compressed.
    private static func readBlock(
        _ installer: Data, at position: Int, limit: Int
    ) throws -> (data: Data, end: Int) {
        var reader = InnoByteReader(installer, at: position)
        let length = try reader.u32()
        let block = try reader.bytes(Int(length & 0x7FFF_FFFF))
        if length >> 31 == 0 {
            guard block.count <= limit else { throw Failure.damaged }
            return (block, reader.position)
        }
        // zlib and bzip2 blocks start with other bytes.
        guard block.first == 0x5D else { throw Failure.unsupportedVersion("compression") }
        return (try LzmaRawDecoder(stream: block).readAll(limit: limit), reader.position)
    }

    /// Returns nil for a path that is not in the install folder, or that
    /// the installer puts together while it runs.
    private static func readPath(_ header: Data, at position: Int) throws -> [String]? {
        var reader = InnoByteReader(header, at: position)
        var text = Data()
        while case let byte = try reader.u8(), byte != 0 {
            let (isVariable, isSpecial) = (byte == 253, byte >= 252)
            if isVariable, text.isEmpty {
                // Two bytes give the number of the variable, such as $INSTDIR.
                try reader.skip(2)
            } else if isSpecial || text.count == maximumPathLength {
                return nil
            } else {
                text.append(byte)
            }
        }
        let parts = String(data: text, encoding: .windowsCP1252)?.split(separator: "\\").map(String.init)
        return parts.flatMap { parts in
            parts.contains { $0 == "." || $0 == ".." || $0.contains("/") } ? nil : parts
        }
    }
}
