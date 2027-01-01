// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Mateo M. Additional terms apply: see ADDITIONAL-TERMS.md.

import Foundation
import XCTest

@testable import GameProbe

final class ManagedMkxpConfigTests: XCTestCase {

    private var tempRoot: URL!

    override func setUpWithError() throws {
        try super.setUpWithError()
        tempRoot = FileManager.default.temporaryDirectory
            .appendingPathComponent("ManagedMkxpConfigTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: tempRoot, withIntermediateDirectories: true)
    }

    override func tearDown() {
        try? FileManager.default.removeItem(at: tempRoot)
        super.tearDown()
    }

    func testOverlayStringPassesSparseKeysThrough() throws {
        let gameDir = tempRoot.appendingPathComponent("Game", isDirectory: true)
        let stateDir = tempRoot.appendingPathComponent("EmpoState", isDirectory: true)
        try FileManager.default.createDirectory(at: gameDir, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: stateDir, withIntermediateDirectories: true)

        try """
            { "fontScale": 1.5 }
            """.write(to: stateDir.appendingPathComponent("mkxp.json"), atomically: true, encoding: .utf8)

        let json = try XCTUnwrap(
            ManagedMkxpConfig.overlayJSONString(
                gameDirectory: gameDir,
                stateDirectory: stateDir
            )
        )
        let payload = try parseOverlayJSON(json)
        XCTAssertEqual(payload["fontScale"] as? Double, 1.5)
        XCTAssertNil(payload["defScreenW"])
        XCTAssertNil(payload["defScreenH"])
    }

    func testAUTF16ConfigIsReadButDoesNotNameTheSaveFolder() throws {
        let gameDir = try XCTUnwrap(tempRoot)
        let text = #"{ /* a */ "rgssVersion": 3, "dataPathApp": "Other" }"#
        // `.utf16` writes a byte order mark.
        try XCTUnwrap(text.data(using: .utf16))
            .write(to: ManagedMkxpConfig.devConfigURL(in: gameDir))

        XCTAssertEqual(ManagedMkxpConfig.loadGameConfig(from: gameDir)?["rgssVersion"] as? Int, 3)
        let dataPath = ManagedMkxpConfig.readDataPath(
            stateDirectory: gameDir.appendingPathComponent("EmpoState"), gameDirectory: gameDir)
        XCTAssertFalse(dataPath.isDeclared)
    }

    /// The library reads each game's file on a thread with a 512 KB
    /// stack. A file that overflows it closes the app at each start.
    func testADeepConfigIsRefusedOnASmallStack() throws {
        let root = try XCTUnwrap(tempRoot)
        let depths = [256, 257, 480, 512, 513, 20_000]
        for comment in ["", "// A comment\n"] {
            let done = expectation(description: "read")
            let thread = Thread {
                for depth in depths {
                    let raw =
                        comment + String(repeating: #"{"a":"#, count: depth) + "1"
                        + String(repeating: "}", count: depth)
                    try? Data(raw.utf8).write(to: root.appendingPathComponent("mkxp.json"))
                    XCTAssertEqual(
                        ManagedMkxpConfig.loadBaseDict(from: root) != nil, depth == 256, "\(depth)")
                }
                done.fulfill()
            }
            thread.stackSize = 512 * 1024
            thread.start()
            wait(for: [done], timeout: 60)
        }
    }

    func testOverlayStringPassesTheSoundFontToAPlainGame() throws {
        let gameDir = tempRoot.appendingPathComponent("Game", isDirectory: true)
        let stateDir = tempRoot.appendingPathComponent("EmpoState", isDirectory: true)
        try FileManager.default.createDirectory(at: gameDir, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: stateDir, withIntermediateDirectories: true)

        let json = try XCTUnwrap(
            ManagedMkxpConfig.overlayJSONString(
                gameDirectory: gameDir,
                stateDirectory: stateDir,
                midiSoundFont: "/SoundFonts/gm.sf2"
            )
        )
        let payload = try parseOverlayJSON(json)
        XCTAssertEqual(payload["midiSoundFont"] as? String, "/SoundFonts/gm.sf2")
    }

    func testGameDefaultsReadTheSoundFontOfTheGame() throws {
        let gameDir = tempRoot.appendingPathComponent("Game", isDirectory: true)
        try FileManager.default.createDirectory(at: gameDir, withIntermediateDirectories: true)
        XCTAssertNil(ManagedMkxpConfig.readGameDefaults(from: gameDir).midiSoundFont)

        try """
            { "midiSoundFont": "Audio/BGM/GMGSx.sf2" }
            """.write(to: gameDir.appendingPathComponent("mkxp.json"), atomically: true, encoding: .utf8)

        XCTAssertEqual(ManagedMkxpConfig.readGameDefaults(from: gameDir).midiSoundFont, "Audio/BGM/GMGSx.sf2")
    }

    func testRenderScaleReadsTheFactorOnlyInHiresMode() throws {
        let gameDir = tempRoot.appendingPathComponent("Game", isDirectory: true)
        try FileManager.default.createDirectory(at: gameDir, withIntermediateDirectories: true)
        let config = gameDir.appendingPathComponent("mkxp.json")
        func renderScale(_ json: String) throws -> MkxpRenderScale? {
            try json.write(to: config, atomically: true, encoding: .utf8)
            return ManagedMkxpConfig.readGameDefaults(from: gameDir).renderScale
        }

        XCTAssertNil(try renderScale(#"{ "framebufferScalingFactor": 2 }"#))
        XCTAssertEqual(try renderScale(#"{ "enableHires": false, "framebufferScalingFactor": 2 }"#), .native)
        XCTAssertEqual(try renderScale(#"{ "enableHires": true }"#), .hires(factor: 1.0))
        XCTAssertEqual(try renderScale(#"{ "enableHires": true, "framebufferScalingFactor": 2 }"#), .hires(factor: 2.0))
    }

    func testNamedSoundFontIsTheFileThatMkxpJsonNames() throws {
        let gameDir = try makeGame(files: ["Audio/BGM/GMGSx.sf2", "Audio/a.sf2"])
        try """
        { "midiSoundFont": "Audio/BGM/GMGSx.sf2" }
        """.write(to: gameDir.appendingPathComponent("mkxp.json"), atomically: true, encoding: .utf8)

        XCTAssertEqual(
            ManagedMkxpConfig.namedSoundFont(in: gameDir)?.path,
            gameDir.appendingPathComponent("Audio/BGM/GMGSx.sf2").path)
    }

    func testNamedSoundFontReadsWindowsSeparators() throws {
        let gameDir = try makeGame(files: ["Audio/BGM/GMGSx.sf2"])
        try #"{ "midiSoundFont": "Audio\\BGM\\GMGSx.sf2" }"#
            .write(to: gameDir.appendingPathComponent("mkxp.json"), atomically: true, encoding: .utf8)

        XCTAssertEqual(
            ManagedMkxpConfig.namedSoundFont(in: gameDir)?.path,
            gameDir.appendingPathComponent("Audio/BGM/GMGSx.sf2").path)
    }

    func testNamedSoundFontIsNilWhenTheGameDoesNotShipIt() throws {
        let gameDir = try makeGame(files: ["Audio/BGM/GMGSx.SF2"])
        try """
        { "midiSoundFont": "soundfont.sf2" }
        """.write(to: gameDir.appendingPathComponent("mkxp.json"), atomically: true, encoding: .utf8)

        XCTAssertNil(ManagedMkxpConfig.namedSoundFont(in: gameDir))
        XCTAssertEqual(try ManagedMkxpConfig.shippedSoundFonts(in: gameDir).files, ["Audio/BGM/GMGSx.SF2"])
    }

    func testShippedSoundFontsPutTheShallowestFirstThenSortByName() throws {
        let gameDir = try makeGame(files: ["Audio/BGM/a.sf2", "c.sf2", "b.dls", "Audio/z.sf2", "notes.txt"])

        XCTAssertEqual(
            try ManagedMkxpConfig.shippedSoundFonts(in: gameDir).files,
            ["b.dls", "c.sf2", "Audio/z.sf2", "Audio/BGM/a.sf2"])
    }

    func testShippedSoundFontsSkipHiddenAndOtherFiles() throws {
        let gameDir = try makeGame(files: [".hidden.sf2", ".git/a.sf2", "Audio/BGM/song.mid", "Audio/font.sf3"])

        XCTAssertEqual(try ManagedMkxpConfig.shippedSoundFonts(in: gameDir).files, [])
    }

    func testShippedSoundFontsStopInACancelledTask() async throws {
        let gameDir = try makeGame(files: ["Audio/a.sf2"])
        let walk = Task {
            withUnsafeCurrentTask { $0?.cancel() }
            return try ManagedMkxpConfig.shippedSoundFonts(in: gameDir)
        }

        do {
            _ = try await walk.value
            XCTFail("A cancelled walk must not return a list")
        } catch is CancellationError {}
    }

    func testShippedSoundFontsKeepTheDateOfEachFolder() throws {
        let gameDir = try makeGame(files: ["Audio/BGM/song.mid", "Graphics/a.png"])
        let found = try ManagedMkxpConfig.shippedSoundFonts(in: gameDir)

        XCTAssertEqual(Set(found.folders.keys), ["", "Audio", "Audio/BGM", "Graphics"])
        for (path, date) in found.folders {
            XCTAssertEqual(ShippedSoundFonts.modificationDate(of: gameDir.appendingPathComponent(path)), date)
        }
        let bgm = gameDir.appendingPathComponent("Audio/BGM")
        try FileManager.default.setAttributes(
            [.modificationDate: Date(timeIntervalSinceNow: -60)], ofItemAtPath: bgm.path)
        let before = try XCTUnwrap(ShippedSoundFonts.modificationDate(of: bgm))
        try Data().write(to: bgm.appendingPathComponent("font.sf2"))
        XCTAssertNotEqual(ShippedSoundFonts.modificationDate(of: bgm), before)
    }

    func testShippedSoundFontsReadPackagesAndNamesInAnyFormButFollowNoLink() throws {
        let gameDir = try makeGame(files: [
            "Audio/a.sf2", "Audio/B.SF2", "Pack.app/in.Dls", "folder.sf2/song.mid",
            "Caf\u{E9}/\u{E9}.sf2", "Cre\u{300}me/e\u{300}.sf2",
        ])
        let fm = FileManager.default
        for (link, target) in [("linked.sf2", "Audio/a.sf2"), ("linked", "Audio"), ("Audio/up", "..")] {
            try fm.createSymbolicLink(
                atPath: gameDir.appendingPathComponent(link).path, withDestinationPath: target)
        }

        let found = try ManagedMkxpConfig.shippedSoundFonts(in: gameDir)

        XCTAssertEqual(
            Set(found.files),
            [
                "linked.sf2", "Audio/a.sf2", "Audio/B.SF2", "Pack.app/in.Dls",
                "Caf\u{E9}/\u{E9}.sf2", "Cr\u{E8}me/\u{E8}.sf2",
            ])
        XCTAssertEqual(
            Set(found.folders.keys),
            ["", "Audio", "Pack.app", "folder.sf2", "Caf\u{E9}", "Cr\u{E8}me"])
    }

    func testShippedSoundFontsReadNothingThroughALinkedGameFolder() throws {
        let link = tempRoot.appendingPathComponent("Linked")
        try FileManager.default.createSymbolicLink(
            at: link, withDestinationURL: makeGame(files: ["Audio/a.sf2"]))

        let found = try ManagedMkxpConfig.shippedSoundFonts(in: link)

        XCTAssertEqual(found.files, [])
        XCTAssertEqual(Set(found.folders.keys), [""])
    }

    func testShippedSoundFontsGoOnAfterAFolderThatCannotBeRead() throws {
        let gameDir = try makeGame(files: ["a/font.sf2", "locked/song.mid", "z/font.sf2"])
        let locked = gameDir.appendingPathComponent("locked").path
        try FileManager.default.setAttributes([.posixPermissions: 0], ofItemAtPath: locked)
        defer { try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: locked) }

        let found = try ManagedMkxpConfig.shippedSoundFonts(in: gameDir)

        XCTAssertEqual(found.files, ["a/font.sf2", "z/font.sf2"])
        XCTAssertEqual(Set(found.folders.keys), ["", "a", "locked", "z"])
    }

    func testFolderEntryAsksTheFileSystemWhenTheListingHasNoType() throws {
        let gameDir = try makeGame(files: ["Audio/a.sf2"])
        let link = gameDir.appendingPathComponent("linked").path
        try FileManager.default.createSymbolicLink(atPath: link, withDestinationPath: "Audio")
        let unknown = Int32(DT_UNKNOWN)

        XCTAssertTrue(
            FolderEntry.isFolder(type: unknown, path: gameDir.appendingPathComponent("Audio").path))
        XCTAssertFalse(
            FolderEntry.isFolder(type: unknown, path: gameDir.appendingPathComponent("Audio/a.sf2").path))
        XCTAssertFalse(FolderEntry.isFolder(type: unknown, path: link))
        XCTAssertFalse(
            FolderEntry.isFolder(type: unknown, path: gameDir.appendingPathComponent("absent").path))
    }

    #if canImport(Darwin)
    func testShippedSoundFontsSkipWhatFinderHides() throws {
        let gameDir = try makeGame(files: ["hidden.sf2", "Hidden/a.sf2", "Audio/a.sf2"])
        for name in ["hidden.sf2", "Hidden"] {
            var url = gameDir.appendingPathComponent(name)
            var values = URLResourceValues()
            values.isHidden = true
            try url.setResourceValues(values)
        }

        let found = try ManagedMkxpConfig.shippedSoundFonts(in: gameDir)

        XCTAssertEqual(found.files, ["Audio/a.sf2"])
        XCTAssertEqual(Set(found.folders.keys), ["", "Audio"])
    }

    func testShippedSoundFontsDoNotAskAboutEachFile() throws {
        let gameDir = try makeGame(files: (0..<2000).map { "Graphics/\($0).png" })

        let before = try systemCallCount()
        _ = try ManagedMkxpConfig.shippedSoundFonts(in: gameDir)
        let calls = try systemCallCount() - before

        XCTAssertLessThan(calls, 1000)
    }

    private func systemCallCount() throws -> Int {
        var info = task_events_info()
        var count = mach_msg_type_number_t(
            MemoryLayout<task_events_info>.size / MemoryLayout<integer_t>.size)
        let result = withUnsafeMutablePointer(to: &info) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                task_info(mach_task_self_, task_flavor_t(TASK_EVENTS_INFO), $0, &count)
            }
        }
        guard result == KERN_SUCCESS else { throw POSIXError(.EIO) }
        return Int(info.syscalls_unix)
    }
    #endif

    private func makeGame(files: [String]) throws -> URL {
        let gameDir = tempRoot.appendingPathComponent("Game", isDirectory: true)
        for file in files {
            let url = gameDir.appendingPathComponent(file)
            try FileManager.default.createDirectory(
                at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try Data().write(to: url)
        }
        try FileManager.default.createDirectory(at: gameDir, withIntermediateDirectories: true)
        return gameDir
    }

    func testOverlayStringReplacesTheSoundFontOfTheGame() throws {
        let gameDir = tempRoot.appendingPathComponent("Game", isDirectory: true)
        let stateDir = tempRoot.appendingPathComponent("EmpoState", isDirectory: true)
        try FileManager.default.createDirectory(at: gameDir, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: stateDir, withIntermediateDirectories: true)

        try """
            { "midiSoundFont": "Audio/BGM/GMGSx.sf2" }
            """.write(to: gameDir.appendingPathComponent("mkxp.json"), atomically: true, encoding: .utf8)

        for path in ["/SoundFonts/gm.sf2", ""] {
            let json = try XCTUnwrap(
                ManagedMkxpConfig.overlayJSONString(
                    gameDirectory: gameDir,
                    stateDirectory: stateDir,
                    midiSoundFont: path
                )
            )
            let payload = try parseOverlayJSON(json)
            XCTAssertEqual(payload["midiSoundFont"] as? String, path)
        }
    }

    func testOverlayStringNeutralizesScreenKeysTheBaseDefines() throws {
        let gameDir = tempRoot.appendingPathComponent("Game", isDirectory: true)
        let stateDir = tempRoot.appendingPathComponent("EmpoState", isDirectory: true)
        try FileManager.default.createDirectory(at: gameDir, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: stateDir, withIntermediateDirectories: true)

        try """
            { "defScreenW": 640, "defScreenH": 480, "smoothScaling": 1 }
            """.write(to: gameDir.appendingPathComponent("mkxp.json"), atomically: true, encoding: .utf8)

        // No user overlay at all: the neutralizing patches alone must
        // still produce an overlay (regression: a plain desktop-shipped
        // config would otherwise reach the engine with defScreen sizing).
        let json = try XCTUnwrap(
            ManagedMkxpConfig.overlayJSONString(
                gameDirectory: gameDir,
                stateDirectory: stateDir
            )
        )
        let payload = try parseOverlayJSON(json)
        XCTAssertEqual(payload["defScreenW"] as? Int, 0)
        XCTAssertEqual(payload["defScreenH"] as? Int, 0)
        XCTAssertNil(payload["smoothScaling"])
    }

    func testOverlayStringHandAddedScreenKeyBeatsZeroPatch() throws {
        let gameDir = tempRoot.appendingPathComponent("Game", isDirectory: true)
        let stateDir = tempRoot.appendingPathComponent("EmpoState", isDirectory: true)
        try FileManager.default.createDirectory(at: gameDir, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: stateDir, withIntermediateDirectories: true)

        try """
            { "defScreenW": 640 }
            """.write(to: gameDir.appendingPathComponent("mkxp.json"), atomically: true, encoding: .utf8)
        try """
            { "defScreenW": 800 }
            """.write(to: stateDir.appendingPathComponent("mkxp.json"), atomically: true, encoding: .utf8)

        let json = try XCTUnwrap(
            ManagedMkxpConfig.overlayJSONString(
                gameDirectory: gameDir,
                stateDirectory: stateDir
            )
        )
        let payload = try parseOverlayJSON(json)
        XCTAssertEqual(payload["defScreenW"] as? Int, 800)
    }

    func testOverlayStringUnparseableBaseNeutralizesConservatively() throws {
        let gameDir = tempRoot.appendingPathComponent("Game", isDirectory: true)
        let stateDir = tempRoot.appendingPathComponent("EmpoState", isDirectory: true)
        try FileManager.default.createDirectory(at: gameDir, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: stateDir, withIntermediateDirectories: true)

        try "{ not json".write(
            to: gameDir.appendingPathComponent("mkxp.json"),
            atomically: true,
            encoding: .utf8
        )

        let json = try XCTUnwrap(
            ManagedMkxpConfig.overlayJSONString(
                gameDirectory: gameDir,
                stateDirectory: stateDir
            )
        )
        let payload = try parseOverlayJSON(json)
        XCTAssertEqual(payload["defScreenW"] as? Int, 0)
        XCTAssertEqual(payload["defScreenH"] as? Int, 0)
    }

    func testOverlayStringAppliesVsyncPatchOnlyWhenConditionsMet() throws {
        let gameDir = tempRoot.appendingPathComponent("Game", isDirectory: true)
        let stateDir = tempRoot.appendingPathComponent("EmpoState", isDirectory: true)
        try FileManager.default.createDirectory(at: gameDir, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: stateDir, withIntermediateDirectories: true)

        try """
            { "vsync": true, "defScreenW": 640 }
            """.write(to: gameDir.appendingPathComponent("mkxp.json"), atomically: true, encoding: .utf8)

        let json = try XCTUnwrap(
            ManagedMkxpConfig.overlayJSONString(
                gameDirectory: gameDir,
                stateDirectory: stateDir
            )
        )
        let payload = try parseOverlayJSON(json)
        XCTAssertEqual(payload["syncToRefreshrate"] as? Bool, true)
        XCTAssertNil(payload["vsync"])
        XCTAssertEqual(payload["defScreenW"] as? Int, 0)
        XCTAssertNil(payload["defScreenH"])
    }

    func testOverlayStringUserSyncToRefreshrateBeatsVsyncPatch() throws {
        let gameDir = tempRoot.appendingPathComponent("Game", isDirectory: true)
        let stateDir = tempRoot.appendingPathComponent("EmpoState", isDirectory: true)
        try FileManager.default.createDirectory(at: gameDir, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: stateDir, withIntermediateDirectories: true)

        try """
            { "vsync": true }
            """.write(to: gameDir.appendingPathComponent("mkxp.json"), atomically: true, encoding: .utf8)
        try """
            { "syncToRefreshrate": false }
            """.write(to: stateDir.appendingPathComponent("mkxp.json"), atomically: true, encoding: .utf8)

        let json = try XCTUnwrap(
            ManagedMkxpConfig.overlayJSONString(
                gameDirectory: gameDir,
                stateDirectory: stateDir
            )
        )
        let payload = try parseOverlayJSON(json)
        XCTAssertEqual(payload["syncToRefreshrate"] as? Bool, false)
    }

    func testOverlayStringUnparseableOverlayYieldsPatchesOnly() throws {
        let gameDir = tempRoot.appendingPathComponent("Game", isDirectory: true)
        let stateDir = tempRoot.appendingPathComponent("EmpoState", isDirectory: true)
        try FileManager.default.createDirectory(at: gameDir, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: stateDir, withIntermediateDirectories: true)

        try """
            { "vsync": true, "defScreenW": 640 }
            """.write(to: gameDir.appendingPathComponent("mkxp.json"), atomically: true, encoding: .utf8)
        try "{ not json".write(
            to: stateDir.appendingPathComponent("mkxp.json"),
            atomically: true,
            encoding: .utf8
        )

        var logged: String?
        let json = try XCTUnwrap(
            ManagedMkxpConfig.overlayJSONString(
                gameDirectory: gameDir,
                stateDirectory: stateDir,
                onUnparseableOverlay: { logged = $0 }
            )
        )
        XCTAssertNotNil(logged)
        let payload = try parseOverlayJSON(json)
        XCTAssertEqual(payload["syncToRefreshrate"] as? Bool, true)
        XCTAssertEqual(payload["defScreenW"] as? Int, 0)
    }

    func testOverlayStringNilWhenNothingToSend() throws {
        let gameDir = tempRoot.appendingPathComponent("Game", isDirectory: true)
        let stateDir = tempRoot.appendingPathComponent("EmpoState", isDirectory: true)
        try FileManager.default.createDirectory(at: gameDir, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: stateDir, withIntermediateDirectories: true)

        XCTAssertNil(
            ManagedMkxpConfig.overlayJSONString(
                gameDirectory: gameDir,
                stateDirectory: stateDir
            )
        )
    }

    func testOverlayStringPassesTheRTPFoldersToAPlainGame() throws {
        let gameDir = tempRoot.appendingPathComponent("Game", isDirectory: true)
        let stateDir = tempRoot.appendingPathComponent("EmpoState", isDirectory: true)
        try FileManager.default.createDirectory(at: gameDir, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: stateDir, withIntermediateDirectories: true)

        let json = try XCTUnwrap(
            ManagedMkxpConfig.overlayJSONString(
                gameDirectory: gameDir,
                stateDirectory: stateDir,
                rtpFolders: ["/RTP/RPGVXAce"]
            )
        )
        XCTAssertEqual(try parseOverlayJSON(json)["RTP"] as? [String], ["/RTP/RPGVXAce"])
    }

    func testOverlayStringKeepsTheRTPsOfTheGameBeforeTheImportedOnes() throws {
        for gameRTP in [#"["Extra.zip"]"#, #""Extra.zip""#] {
            let gameDir = tempRoot.appendingPathComponent("Game-\(UUID().uuidString)", isDirectory: true)
            let stateDir = tempRoot.appendingPathComponent("EmpoState-\(UUID().uuidString)", isDirectory: true)
            try FileManager.default.createDirectory(at: gameDir, withIntermediateDirectories: true)
            try FileManager.default.createDirectory(at: stateDir, withIntermediateDirectories: true)

            try #"{ "RTP": \#(gameRTP) }"#
                .write(to: gameDir.appendingPathComponent("mkxp.json"), atomically: true, encoding: .utf8)

            let json = try XCTUnwrap(
                ManagedMkxpConfig.overlayJSONString(
                    gameDirectory: gameDir,
                    stateDirectory: stateDir,
                    rtpFolders: ["/RTP/Standard", "/RTP/RPGVX"]
                )
            )
            XCTAssertEqual(
                try parseOverlayJSON(json)["RTP"] as? [String], ["Extra.zip", "/RTP/Standard", "/RTP/RPGVX"],
                gameRTP)
        }
    }

    func testOverlayStringAddsTheImportedRTPsToTheRTPsOfTheOverlay() throws {
        let gameDir = tempRoot.appendingPathComponent("Game", isDirectory: true)
        let stateDir = tempRoot.appendingPathComponent("EmpoState", isDirectory: true)
        try FileManager.default.createDirectory(at: gameDir, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: stateDir, withIntermediateDirectories: true)
        try #"{ "RTP": ["Game.zip"] }"#
            .write(to: gameDir.appendingPathComponent("mkxp.json"), atomically: true, encoding: .utf8)
        try #"{ "RTP": "Extra.zip" }"#
            .write(
                to: ManagedMkxpConfig.overlayConfigURL(in: stateDir), atomically: true, encoding: .utf8)

        let json = try XCTUnwrap(
            ManagedMkxpConfig.overlayJSONString(
                gameDirectory: gameDir,
                stateDirectory: stateDir,
                rtpFolders: ["/RTP/RPGVXAce"]
            )
        )
        XCTAssertEqual(try parseOverlayJSON(json)["RTP"] as? [String], ["Extra.zip", "/RTP/RPGVXAce"])
    }

    func testOverlayStringSendsNoRTPKeyWithoutImportedRTPs() throws {
        let gameDir = tempRoot.appendingPathComponent("Game", isDirectory: true)
        let stateDir = tempRoot.appendingPathComponent("EmpoState", isDirectory: true)
        try FileManager.default.createDirectory(at: gameDir, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: stateDir, withIntermediateDirectories: true)

        try """
            { "RTP": ["Extra.zip"], "defScreenW": 800 }
            """.write(to: gameDir.appendingPathComponent("mkxp.json"), atomically: true, encoding: .utf8)

        let json = try XCTUnwrap(
            ManagedMkxpConfig.overlayJSONString(gameDirectory: gameDir, stateDirectory: stateDir))
        XCTAssertNil(try parseOverlayJSON(json)["RTP"])
    }

    func testOverlayStringNilForPlainBaseWithoutSpecialKeys() throws {
        let gameDir = tempRoot.appendingPathComponent("Game", isDirectory: true)
        let stateDir = tempRoot.appendingPathComponent("EmpoState", isDirectory: true)
        try FileManager.default.createDirectory(at: gameDir, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: stateDir, withIntermediateDirectories: true)

        try """
            { "smoothScaling": 1, "patches": ["base.zip"] }
            """.write(to: gameDir.appendingPathComponent("mkxp.json"), atomically: true, encoding: .utf8)

        XCTAssertNil(
            ManagedMkxpConfig.overlayJSONString(
                gameDirectory: gameDir,
                stateDirectory: stateDir
            )
        )
    }

    func testUIWritePreservesHandAddedOverlayKeys() throws {
        let gameDir = tempRoot.appendingPathComponent("Game", isDirectory: true)
        let stateDir = tempRoot.appendingPathComponent("EmpoState", isDirectory: true)
        try FileManager.default.createDirectory(at: gameDir, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: stateDir, withIntermediateDirectories: true)

        try """
            { "smoothScaling": 1 }
            """.write(to: gameDir.appendingPathComponent("mkxp.json"), atomically: true, encoding: .utf8)
        try """
            { "frameRate": 120, "smoothScaling": 0 }
            """.write(to: stateDir.appendingPathComponent("mkxp.json"), atomically: true, encoding: .utf8)

        XCTAssertTrue(
            ManagedMkxpConfig.updateManaged(
                overrides: MkxpEngineValues(fontScale: 1.2),
                stateDirectory: stateDir,
                gameDirectory: gameDir
            )
        )

        let overlayData = try Data(
            contentsOf: stateDir.appendingPathComponent("mkxp.json"))
        let overlay = try XCTUnwrap(
            JSONSerialization.jsonObject(with: overlayData) as? [String: Any])
        XCTAssertEqual(overlay["frameRate"] as? Int, 120)
        XCTAssertEqual(overlay["smoothScaling"] as? Int, 0)
        XCTAssertEqual(overlay["fontScale"] as? Double, 1.2)

        let json = try XCTUnwrap(
            ManagedMkxpConfig.overlayJSONString(
                gameDirectory: gameDir,
                stateDirectory: stateDir
            )
        )
        let payload = try parseOverlayJSON(json)
        XCTAssertEqual(payload["frameRate"] as? Int, 120)
        XCTAssertEqual(payload["fontScale"] as? Double, 1.2)
    }

    func testUnparseableBaseAllowsOverlayWrites() throws {
        let gameDir = tempRoot.appendingPathComponent("Game", isDirectory: true)
        let stateDir = tempRoot.appendingPathComponent("EmpoState", isDirectory: true)
        try FileManager.default.createDirectory(at: gameDir, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: stateDir, withIntermediateDirectories: true)

        try "{ not json".write(
            to: gameDir.appendingPathComponent("mkxp.json"),
            atomically: true,
            encoding: .utf8
        )

        XCTAssertTrue(ManagedMkxpConfig.isDevConfigUnparseable(gameDirectory: gameDir))
        XCTAssertTrue(
            ManagedMkxpConfig.updateManaged(
                overrides: MkxpEngineValues(smoothScaling: true),
                stateDirectory: stateDir,
                gameDirectory: gameDir
            )
        )

        let overlay = try readOverlayConfig(stateDir)
        XCTAssertEqual(overlay["smoothScaling"] as? Int, 1)
    }

    func testWriteOverlayStoresOnlyEngineKeys() throws {
        let stateDir = tempRoot.appendingPathComponent("EmpoState", isDirectory: true)
        try FileManager.default.createDirectory(at: stateDir, withIntermediateDirectories: true)

        XCTAssertTrue(
            ManagedMkxpConfig.writeOverlay(
                overrides: MkxpEngineValues(fontScale: 1.5),
                stateDirectory: stateDir
            )
        )

        let overlay = try readOverlayConfig(stateDir)
        XCTAssertEqual(overlay["fontScale"] as? Double, 1.5)
        XCTAssertNil(overlay["patches"])
    }

    func testResetFieldRemovesOverlayKey() throws {
        let gameDir = tempRoot.appendingPathComponent("Game", isDirectory: true)
        let stateDir = tempRoot.appendingPathComponent("EmpoState", isDirectory: true)
        try FileManager.default.createDirectory(at: gameDir, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: stateDir, withIntermediateDirectories: true)

        try """
            { "fontScale": 1.2 }
            """.write(to: gameDir.appendingPathComponent("mkxp.json"), atomically: true, encoding: .utf8)
        try """
            { "fontScale": 2.0, "frameRate": 120 }
            """.write(to: stateDir.appendingPathComponent("mkxp.json"), atomically: true, encoding: .utf8)

        XCTAssertTrue(
            ManagedMkxpConfig.resetField(
                .fontScale,
                stateDirectory: stateDir,
                gameDirectory: gameDir
            )
        )

        // The hand-added non-engine key survives. Only the reset
        // key is gone.
        let overlay = try readOverlayConfig(stateDir)
        XCTAssertNil(overlay["fontScale"])
        XCTAssertEqual(overlay["frameRate"] as? Int, 120)
    }

    func testResetLastFieldDeletesTheEmptyOverlay() throws {
        let gameDir = tempRoot.appendingPathComponent("Game", isDirectory: true)
        let stateDir = tempRoot.appendingPathComponent("EmpoState", isDirectory: true)
        try FileManager.default.createDirectory(at: gameDir, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: stateDir, withIntermediateDirectories: true)

        try """
            { "fontScale": 2.0 }
            """.write(to: stateDir.appendingPathComponent("mkxp.json"), atomically: true, encoding: .utf8)

        XCTAssertTrue(
            ManagedMkxpConfig.resetField(
                .fontScale,
                stateDirectory: stateDir,
                gameDirectory: gameDir
            )
        )

        XCTAssertFalse(FileManager.default.fileExists(
            atPath: ManagedMkxpConfig.overlayConfigURL(in: stateDir).path
        ))
    }

    func testResetFieldVsyncRemovesHandWrittenVsyncKey() throws {
        let gameDir = tempRoot.appendingPathComponent("Game", isDirectory: true)
        let stateDir = tempRoot.appendingPathComponent("EmpoState", isDirectory: true)
        try FileManager.default.createDirectory(at: gameDir, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: stateDir, withIntermediateDirectories: true)

        try """
            { "vsync": true, "frameRate": 120 }
            """.write(to: stateDir.appendingPathComponent("mkxp.json"), atomically: true, encoding: .utf8)

        XCTAssertTrue(
            ManagedMkxpConfig.resetField(
                .vsync,
                stateDirectory: stateDir,
                gameDirectory: gameDir
            )
        )

        let overlay = try readOverlayConfig(stateDir)
        XCTAssertNil(overlay["vsync"])
        XCTAssertNil(overlay["syncToRefreshrate"])
        XCTAssertEqual(overlay["frameRate"] as? Int, 120)
    }

    func testResetAllKeepsHandAddedNonEngineKeys() throws {
        let gameDir = tempRoot.appendingPathComponent("Game", isDirectory: true)
        let stateDir = tempRoot.appendingPathComponent("EmpoState", isDirectory: true)
        try FileManager.default.createDirectory(at: gameDir, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: stateDir, withIntermediateDirectories: true)

        try """
            {
              "fontScale": 2.0,
              "pathCache": false,
              "enableHires": true,
              "framebufferScalingFactor": 2.0,
              "frameRate": 120
            }
            """.write(to: stateDir.appendingPathComponent("mkxp.json"), atomically: true, encoding: .utf8)

        XCTAssertTrue(
            ManagedMkxpConfig.resetAllEngineFields(
                stateDirectory: stateDir,
                gameDirectory: gameDir
            )
        )

        let overlay = try readOverlayConfig(stateDir)
        XCTAssertEqual(overlay as NSDictionary, ["frameRate": 120] as NSDictionary)
    }

    func testResetAllDeletesEmptyOverlay() throws {
        let gameDir = tempRoot.appendingPathComponent("Game", isDirectory: true)
        let stateDir = tempRoot.appendingPathComponent("EmpoState", isDirectory: true)
        try FileManager.default.createDirectory(at: gameDir, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: stateDir, withIntermediateDirectories: true)

        try """
            { "fontScale": 2.0, "pathCache": false }
            """.write(to: stateDir.appendingPathComponent("mkxp.json"), atomically: true, encoding: .utf8)

        XCTAssertTrue(
            ManagedMkxpConfig.resetAllEngineFields(
                stateDirectory: stateDir,
                gameDirectory: gameDir
            )
        )

        XCTAssertFalse(FileManager.default.fileExists(
            atPath: ManagedMkxpConfig.overlayConfigURL(in: stateDir).path
        ))
    }

    func testLegacyMigrationBuildsSparseOverlayAndStripsKeys() throws {
        let gameDir = tempRoot.appendingPathComponent("Game", isDirectory: true)
        let stateDir = tempRoot.appendingPathComponent("EmpoState", isDirectory: true)
        try FileManager.default.createDirectory(at: gameDir, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: stateDir, withIntermediateDirectories: true)

        try """
            {
              "pathCache": true,
              "patches": ["keep-me.zip"]
            }
            """.write(to: gameDir.appendingPathComponent("mkxp.json"), atomically: true, encoding: .utf8)

        try """
            {
              "smoothScaling": 1,
              "fontScale": 9.9,
              "patches": ["stale.zip"]
            }
            """.write(to: stateDir.appendingPathComponent("mkxp.json"), atomically: true, encoding: .utf8)

        let settingsJSON = """
            {
              "smoothScaling": true,
              "renderScale": "x2",
              "speedMultiplier": 4,
              "vsync": false
            }
            """
        try settingsJSON.write(
            to: stateDir.appendingPathComponent("game_settings.json"),
            atomically: true,
            encoding: .utf8
        )

        XCTAssertTrue(
            ManagedMkxpConfig.migrateLegacyEngineSettingsIfNeeded(
                stateDirectory: stateDir,
                gameDirectory: gameDir
            )
        )

        let overlay = try readOverlayConfig(stateDir)
        XCTAssertNil(overlay["smoothScaling"])
        XCTAssertEqual(overlay["enableHires"] as? Bool, true)
        XCTAssertEqual(overlay["framebufferScalingFactor"] as? Double, 2.0)
        XCTAssertEqual(overlay["syncToRefreshrate"] as? Bool, false)
        XCTAssertNil(overlay["pathCache"])
        XCTAssertNil(overlay["patches"])
        // The migration REBUILDS the overlay. The pre-existing
        // overlay's stale engine key must be gone, not merged in.
        XCTAssertNil(overlay["fontScale"])

        let settingsData = try Data(contentsOf: stateDir.appendingPathComponent("game_settings.json"))
        let settings = try XCTUnwrap(JSONSerialization.jsonObject(with: settingsData) as? [String: Any])
        XCTAssertEqual(settings["speedMultiplier"] as? Int, 4)
        XCTAssertEqual(settings["smoothScaling"] as? Bool, true)
        XCTAssertNil(settings["renderScale"])
        XCTAssertNil(settings["vsync"])

        XCTAssertTrue(
            ManagedMkxpConfig.migrateLegacyEngineSettingsIfNeeded(
                stateDirectory: stateDir,
                gameDirectory: gameDir
            )
        )
        // The repeat call is a no-op: the overlay dict stays
        // identical, not only "returned true".
        let overlayAfterRepeat = try readOverlayConfig(stateDir)
        XCTAssertEqual(overlay as NSDictionary, overlayAfterRepeat as NSDictionary)
    }

    func testLegacyMigrationRenderScaleX1DisablesHiresWithoutFactor() throws {
        let gameDir = tempRoot.appendingPathComponent("Game", isDirectory: true)
        let stateDir = tempRoot.appendingPathComponent("EmpoState", isDirectory: true)
        try FileManager.default.createDirectory(at: gameDir, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: stateDir, withIntermediateDirectories: true)
        try """
            { "renderScale": "x1" }
            """.write(
            to: stateDir.appendingPathComponent("game_settings.json"),
            atomically: true, encoding: .utf8)

        XCTAssertTrue(
            ManagedMkxpConfig.migrateLegacyEngineSettingsIfNeeded(
                stateDirectory: stateDir, gameDirectory: gameDir))

        let overlay = try readOverlayConfig(stateDir)
        XCTAssertEqual(overlay["enableHires"] as? Bool, false)
        XCTAssertNil(overlay["framebufferScalingFactor"])
    }

    func testLegacyMigrationRenderScaleX4EnablesHiresWithFactor() throws {
        let gameDir = tempRoot.appendingPathComponent("Game", isDirectory: true)
        let stateDir = tempRoot.appendingPathComponent("EmpoState", isDirectory: true)
        try FileManager.default.createDirectory(at: gameDir, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: stateDir, withIntermediateDirectories: true)
        try """
            { "renderScale": "x4" }
            """.write(
            to: stateDir.appendingPathComponent("game_settings.json"),
            atomically: true, encoding: .utf8)

        XCTAssertTrue(
            ManagedMkxpConfig.migrateLegacyEngineSettingsIfNeeded(
                stateDirectory: stateDir, gameDirectory: gameDir))

        let overlay = try readOverlayConfig(stateDir)
        XCTAssertEqual(overlay["enableHires"] as? Bool, true)
        XCTAssertEqual(overlay["framebufferScalingFactor"] as? Double, 4.0)
    }

    func testLegacyMigrationUnknownRenderScaleEmitsNeitherKey() throws {
        let gameDir = tempRoot.appendingPathComponent("Game", isDirectory: true)
        let stateDir = tempRoot.appendingPathComponent("EmpoState", isDirectory: true)
        try FileManager.default.createDirectory(at: gameDir, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: stateDir, withIntermediateDirectories: true)
        // pathCache keeps the rebuilt overlay non-empty, so the
        // file survives and the absent keys are observable.
        try """
            { "renderScale": "x8", "pathCache": true }
            """.write(
            to: stateDir.appendingPathComponent("game_settings.json"),
            atomically: true, encoding: .utf8)

        XCTAssertTrue(
            ManagedMkxpConfig.migrateLegacyEngineSettingsIfNeeded(
                stateDirectory: stateDir, gameDirectory: gameDir))

        let overlay = try readOverlayConfig(stateDir)
        XCTAssertEqual(overlay["pathCache"] as? Bool, true)
        XCTAssertNil(overlay["enableHires"])
        XCTAssertNil(overlay["framebufferScalingFactor"])
    }

    func testReadEffectiveMergesBaseAndOverlay() throws {
        let gameDir = tempRoot.appendingPathComponent("Game", isDirectory: true)
        let stateDir = tempRoot.appendingPathComponent("EmpoState", isDirectory: true)
        try FileManager.default.createDirectory(at: gameDir, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: stateDir, withIntermediateDirectories: true)

        try """
            { "fontScale": 1.2, "pathCache": true }
            """.write(to: gameDir.appendingPathComponent("mkxp.json"), atomically: true, encoding: .utf8)
        try """
            { "fontScale": 2.0 }
            """.write(to: stateDir.appendingPathComponent("mkxp.json"), atomically: true, encoding: .utf8)

        let effective = ManagedMkxpConfig.readEffective(
            stateDirectory: stateDir,
            gameDirectory: gameDir
        )
        XCTAssertEqual(effective.fontScale, 2.0)
        XCTAssertEqual(effective.pathCache, true)
        XCTAssertEqual(
            ManagedMkxpConfig.provenance(for: .fontScale, stateDirectory: stateDir),
            .yours
        )
        XCTAssertEqual(
            ManagedMkxpConfig.provenance(for: .pathCache, stateDirectory: stateDir),
            .game
        )
    }

    func testReadDataPathAbsentByDefault() throws {
        let gameDir = tempRoot.appendingPathComponent("Game", isDirectory: true)
        let stateDir = tempRoot.appendingPathComponent("EmpoState", isDirectory: true)
        try FileManager.default.createDirectory(at: gameDir, withIntermediateDirectories: true)

        let dataPath = ManagedMkxpConfig.readDataPath(
            stateDirectory: stateDir, gameDirectory: gameDir)
        XCTAssertNil(dataPath.org)
        XCTAssertNil(dataPath.app)
        XCTAssertFalse(dataPath.isDeclared)
    }

    func testReadDataPathFromBaseConfig() throws {
        let gameDir = tempRoot.appendingPathComponent("Game", isDirectory: true)
        let stateDir = tempRoot.appendingPathComponent("EmpoState", isDirectory: true)
        try FileManager.default.createDirectory(at: gameDir, withIntermediateDirectories: true)

        try """
            {
                // JSON5-style comment must not break the read
                "dataPathOrg": ".",
                "dataPathApp": "reborn",
            }
            """.write(to: gameDir.appendingPathComponent("mkxp.json"), atomically: true, encoding: .utf8)

        let dataPath = ManagedMkxpConfig.readDataPath(
            stateDirectory: stateDir, gameDirectory: gameDir)
        XCTAssertEqual(dataPath.org, ".")
        XCTAssertEqual(dataPath.app, "reborn")
        XCTAssertTrue(dataPath.isDeclared)
    }

    func testReadDataPathOverlayWinsOverBase() throws {
        let gameDir = tempRoot.appendingPathComponent("Game", isDirectory: true)
        let stateDir = tempRoot.appendingPathComponent("EmpoState", isDirectory: true)
        try FileManager.default.createDirectory(at: gameDir, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: stateDir, withIntermediateDirectories: true)

        try """
            { "dataPathOrg": "dev", "dataPathApp": "game" }
            """.write(to: gameDir.appendingPathComponent("mkxp.json"), atomically: true, encoding: .utf8)
        try """
            { "dataPathApp": "game-v2" }
            """.write(to: stateDir.appendingPathComponent("mkxp.json"), atomically: true, encoding: .utf8)

        let dataPath = ManagedMkxpConfig.readDataPath(
            stateDirectory: stateDir, gameDirectory: gameDir)
        XCTAssertEqual(dataPath.org, "dev")
        XCTAssertEqual(dataPath.app, "game-v2")
    }

    func testReadDataPathBlankAndNonStringValuesReadAsAbsent() throws {
        let gameDir = tempRoot.appendingPathComponent("Game", isDirectory: true)
        let stateDir = tempRoot.appendingPathComponent("EmpoState", isDirectory: true)
        try FileManager.default.createDirectory(at: gameDir, withIntermediateDirectories: true)

        try """
            { "dataPathOrg": "   ", "dataPathApp": 42 }
            """.write(to: gameDir.appendingPathComponent("mkxp.json"), atomically: true, encoding: .utf8)

        let dataPath = ManagedMkxpConfig.readDataPath(
            stateDirectory: stateDir, gameDirectory: gameDir)
        XCTAssertNil(dataPath.org)
        XCTAssertNil(dataPath.app)
        XCTAssertFalse(dataPath.isDeclared)
    }

    func testReadDataPathBlankOverlayValueRemovesBaseValue() throws {
        // A blank overlay string does not fall through to the base
        // value. It reads as absent for the merged pair.
        let gameDir = tempRoot.appendingPathComponent("Game", isDirectory: true)
        let stateDir = tempRoot.appendingPathComponent("EmpoState", isDirectory: true)
        try FileManager.default.createDirectory(at: gameDir, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: stateDir, withIntermediateDirectories: true)

        try """
            { "dataPathOrg": "dev", "dataPathApp": "game" }
            """.write(to: gameDir.appendingPathComponent("mkxp.json"), atomically: true, encoding: .utf8)
        try """
            { "dataPathApp": "   " }
            """.write(to: stateDir.appendingPathComponent("mkxp.json"), atomically: true, encoding: .utf8)

        let dataPath = ManagedMkxpConfig.readDataPath(
            stateDirectory: stateDir, gameDirectory: gameDir)
        XCTAssertEqual(dataPath.org, "dev")
        XCTAssertNil(dataPath.app)
    }

    func testReadDataPathNullOverlayValueRemovesBaseValue() throws {
        // A JSON null in the overlay overwrites the base value in
        // the merged dict. The null is not a string, so the key
        // reads as absent.
        let gameDir = tempRoot.appendingPathComponent("Game", isDirectory: true)
        let stateDir = tempRoot.appendingPathComponent("EmpoState", isDirectory: true)
        try FileManager.default.createDirectory(at: gameDir, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: stateDir, withIntermediateDirectories: true)

        try """
            { "dataPathOrg": "dev", "dataPathApp": "game" }
            """.write(to: gameDir.appendingPathComponent("mkxp.json"), atomically: true, encoding: .utf8)
        try """
            { "dataPathApp": null }
            """.write(to: stateDir.appendingPathComponent("mkxp.json"), atomically: true, encoding: .utf8)

        let dataPath = ManagedMkxpConfig.readDataPath(
            stateDirectory: stateDir, gameDirectory: gameDir)
        XCTAssertEqual(dataPath.org, "dev")
        XCTAssertNil(dataPath.app)
    }

    func testDisplayMigrationMovesKeysAndKeepsMkxpKeys() throws {
        let stateDir = tempRoot.appendingPathComponent("EmpoState", isDirectory: true)
        try FileManager.default.createDirectory(at: stateDir, withIntermediateDirectories: true)
        try """
            { "smoothScaling": 1, "fixedAspectRatio": false, "fontScale": 1.5 }
            """.write(to: stateDir.appendingPathComponent("mkxp.json"), atomically: true, encoding: .utf8)
        try """
            { "speedMultiplier": 4, "smoothScaling": null, "fixedAspectRatio": null }
            """.write(
            to: stateDir.appendingPathComponent("game_settings.json"),
            atomically: true, encoding: .utf8)

        XCTAssertTrue(ManagedMkxpConfig.migrateDisplaySettingsIfNeeded(stateDirectory: stateDir))

        let settings = try readSettings(stateDir)
        XCTAssertEqual(settings["smoothScaling"] as? Bool, true)
        XCTAssertEqual(settings["fixedAspectRatio"] as? Bool, false)
        XCTAssertEqual(settings["speedMultiplier"] as? Int, 4)
        let overlay = try readOverlayConfig(stateDir)
        XCTAssertNil(overlay["smoothScaling"])
        XCTAssertNil(overlay["fixedAspectRatio"])
        XCTAssertEqual(overlay["fontScale"] as? Double, 1.5)

        XCTAssertTrue(ManagedMkxpConfig.migrateDisplaySettingsIfNeeded(stateDirectory: stateDir))
        XCTAssertEqual(try readSettings(stateDir) as NSDictionary, settings as NSDictionary)
    }

    func testDisplayMigrationBeforeLegacyMigrationKeepsDisplayValues() throws {
        let gameDir = tempRoot.appendingPathComponent("Game", isDirectory: true)
        let stateDir = tempRoot.appendingPathComponent("EmpoState", isDirectory: true)
        try FileManager.default.createDirectory(at: gameDir, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: stateDir, withIntermediateDirectories: true)
        try """
            { "fixedAspectRatio": false }
            """.write(to: stateDir.appendingPathComponent("mkxp.json"), atomically: true, encoding: .utf8)
        try """
            { "renderScale": "x2" }
            """.write(
            to: stateDir.appendingPathComponent("game_settings.json"),
            atomically: true, encoding: .utf8)

        XCTAssertTrue(ManagedMkxpConfig.migrateDisplaySettingsIfNeeded(stateDirectory: stateDir))
        XCTAssertTrue(
            ManagedMkxpConfig.migrateLegacyEngineSettingsIfNeeded(
                stateDirectory: stateDir,
                gameDirectory: gameDir
            )
        )

        let settings = try readSettings(stateDir)
        XCTAssertEqual(settings["fixedAspectRatio"] as? Bool, false)
        XCTAssertNil(settings["renderScale"])
        XCTAssertEqual(try readOverlayConfig(stateDir)["enableHires"] as? Bool, true)
    }

    func testLegacyMigrationMovesTheDisplayValuesFirst() throws {
        let gameDir = tempRoot.appendingPathComponent("Game", isDirectory: true)
        let stateDir = tempRoot.appendingPathComponent("EmpoState", isDirectory: true)
        try FileManager.default.createDirectory(at: stateDir, withIntermediateDirectories: true)
        try """
            { "fixedAspectRatio": false }
            """.write(to: stateDir.appendingPathComponent("mkxp.json"), atomically: true, encoding: .utf8)
        try """
            { "renderScale": "x2" }
            """.write(
            to: stateDir.appendingPathComponent("game_settings.json"),
            atomically: true, encoding: .utf8)

        XCTAssertTrue(
            ManagedMkxpConfig.migrateLegacyEngineSettingsIfNeeded(
                stateDirectory: stateDir, gameDirectory: gameDir))

        XCTAssertEqual(try readSettings(stateDir)["fixedAspectRatio"] as? Bool, false)
        XCTAssertEqual(try readOverlayConfig(stateDir)["enableHires"] as? Bool, true)
    }

    #if canImport(Darwin)
    func testLegacyMigrationKeepsTheNewOverlayAndRunsAgainWhenTheStripFails() throws {
        let gameDir = tempRoot.appendingPathComponent("Game", isDirectory: true)
        let stateDir = tempRoot.appendingPathComponent("EmpoState", isDirectory: true)
        try FileManager.default.createDirectory(at: stateDir, withIntermediateDirectories: true)
        let settingsURL = stateDir.appendingPathComponent("game_settings.json")
        try #"{ "fontScale": 2.0 }"#.write(
            to: stateDir.appendingPathComponent("mkxp.json"), atomically: true, encoding: .utf8)
        try #"{ "renderScale": "x2" }"#.write(to: settingsURL, atomically: true, encoding: .utf8)
        // An immutable file cannot be replaced, so the strip fails.
        try FileManager.default.setAttributes([.immutable: true], ofItemAtPath: settingsURL.path)
        defer {
            try? FileManager.default.setAttributes(
                [.immutable: false], ofItemAtPath: settingsURL.path)
        }

        XCTAssertFalse(
            ManagedMkxpConfig.migrateLegacyEngineSettingsIfNeeded(
                stateDirectory: stateDir, gameDirectory: gameDir))

        XCTAssertEqual(try readOverlayConfig(stateDir)["enableHires"] as? Bool, true)
        XCTAssertTrue(ManagedMkxpConfig.gameSettingsContainsLegacyEngineKeys(at: stateDir))
    }
    #endif

    func testDisplayMigrationRemovesEmptyOverlayAndKeepsSettingsValue() throws {
        let stateDir = tempRoot.appendingPathComponent("EmpoState", isDirectory: true)
        try FileManager.default.createDirectory(at: stateDir, withIntermediateDirectories: true)
        try """
            { "smoothScaling": true, "fixedAspectRatio": false }
            """.write(to: stateDir.appendingPathComponent("mkxp.json"), atomically: true, encoding: .utf8)
        try """
            { "smoothScaling": false }
            """.write(
            to: stateDir.appendingPathComponent("game_settings.json"),
            atomically: true, encoding: .utf8)

        XCTAssertTrue(ManagedMkxpConfig.migrateDisplaySettingsIfNeeded(stateDirectory: stateDir))

        let settings = try readSettings(stateDir)
        XCTAssertEqual(settings["smoothScaling"] as? Bool, false)
        XCTAssertEqual(settings["fixedAspectRatio"] as? Bool, false)
        XCTAssertFalse(
            FileManager.default.fileExists(
                atPath: ManagedMkxpConfig.overlayConfigURL(in: stateDir).path))
    }

    func testDisplayMigrationReplacesUnreadableSettingsFile() throws {
        let stateDir = tempRoot.appendingPathComponent("EmpoState", isDirectory: true)
        try FileManager.default.createDirectory(at: stateDir, withIntermediateDirectories: true)
        try """
            { "smoothScaling": 1 }
            """.write(to: stateDir.appendingPathComponent("mkxp.json"), atomically: true, encoding: .utf8)
        try "{ not json".write(
            to: stateDir.appendingPathComponent("game_settings.json"),
            atomically: true, encoding: .utf8)

        XCTAssertTrue(ManagedMkxpConfig.migrateDisplaySettingsIfNeeded(stateDirectory: stateDir))
        XCTAssertEqual(try readSettings(stateDir)["smoothScaling"] as? Bool, true)
        XCTAssertFalse(
            FileManager.default.fileExists(
                atPath: ManagedMkxpConfig.overlayConfigURL(in: stateDir).path))
    }

    func testOverlayStringAppliesOverrides() throws {
        let gameDir = tempRoot.appendingPathComponent("Game", isDirectory: true)
        let stateDir = tempRoot.appendingPathComponent("EmpoState", isDirectory: true)
        try FileManager.default.createDirectory(at: gameDir, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: stateDir, withIntermediateDirectories: true)
        try """
            { "fontScale": 1.5 }
            """.write(to: stateDir.appendingPathComponent("mkxp.json"), atomically: true, encoding: .utf8)

        let json = try XCTUnwrap(
            ManagedMkxpConfig.overlayJSONString(
                gameDirectory: gameDir,
                stateDirectory: stateDir,
                overrides: MkxpEngineValues(smoothScaling: true, fixedAspectRatio: false)
            )
        )
        let payload = try parseOverlayJSON(json)
        XCTAssertEqual(payload["smoothScaling"] as? Int, 1)
        XCTAssertEqual(payload["fixedAspectRatio"] as? Bool, false)
        XCTAssertEqual(payload["fontScale"] as? Double, 1.5)
    }

    func testOverlayDefinesRenderScaleWithOnlyScalingFactor() throws {
        let stateDir = tempRoot.appendingPathComponent("EmpoState", isDirectory: true)
        try FileManager.default.createDirectory(at: stateDir, withIntermediateDirectories: true)

        try """
            { "framebufferScalingFactor": 2.0 }
            """.write(to: stateDir.appendingPathComponent("mkxp.json"), atomically: true, encoding: .utf8)

        XCTAssertTrue(ManagedMkxpConfig.overlayDefines(.renderScale, in: stateDir))
        XCTAssertFalse(ManagedMkxpConfig.overlayDefines(.fontScale, in: stateDir))
    }

    func testRemoveLegacyEngineConfigDirectory() throws {
        let stateDir = tempRoot.appendingPathComponent("EmpoState", isDirectory: true)
        let engineDir = stateDir.appendingPathComponent(".engine", isDirectory: true)
        try FileManager.default.createDirectory(at: engineDir, withIntermediateDirectories: true)
        try "{\"smoothScaling\":0}".write(
            to: engineDir.appendingPathComponent("mkxp.json"),
            atomically: true,
            encoding: .utf8
        )

        ManagedMkxpConfig.removeLegacyEngineConfigDirectory(in: stateDir)
        XCTAssertFalse(FileManager.default.fileExists(atPath: engineDir.path))
    }

    private func readOverlayConfig(_ stateDir: URL) throws -> [String: Any] {
        let url = ManagedMkxpConfig.overlayConfigURL(in: stateDir)
        let raw = try String(contentsOf: url, encoding: .utf8)
        return try XCTUnwrap(JSONSerialization.jsonObject(with: Data(raw.utf8)) as? [String: Any])
    }

    private func readSettings(_ stateDir: URL) throws -> [String: Any] {
        let data = try Data(contentsOf: stateDir.appendingPathComponent("game_settings.json"))
        return try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
    }

    private func parseOverlayJSON(_ json: String) throws -> [String: Any] {
        try XCTUnwrap(JSONSerialization.jsonObject(with: Data(json.utf8)) as? [String: Any])
    }
}
