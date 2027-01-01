// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Mateo M. Additional terms apply: see ADDITIONAL-TERMS.md.

import XCTest

@testable import Empo

final class GameCoresTests: XCTestCase {
    /// The screen names a core when the app can open it, and stays
    /// silent when it cannot.
    func testTheScreenNamesEveryCoreTheAppCanOpen() throws {
        let frameworks = try XCTUnwrap(Bundle.main.privateFrameworksURL)

        for core in GameCores.all {
            let binary =
                frameworks
                .appendingPathComponent("\(core.framework).framework")
                .appendingPathComponent(core.framework)
            let inBundle = FileManager.default.fileExists(atPath: binary.path)
            XCTAssertEqual(
                core.isInThisBuild, inBundle,
                "\(core.framework): the screen says \(core.isInThisBuild), the bundle says \(inBundle)")
        }
    }

    func testEveryCoreOnTheScreenCarriesAVersion() {
        XCTAssertFalse(GameCores.inThisBuild.isEmpty, "this build runs no game")
        for core in GameCores.inThisBuild {
            XCTAssertNotEqual(
                core.version, "unknown",
                "\(core.framework).framework has no EmpoCoreVersion in its Info.plist")
        }
    }

    func testEveryCoreHasItsOwnFramework() {
        XCTAssertEqual(Set(GameCores.all.map(\.framework)).count, GameCores.all.count)
    }

    /// A zero mask makes the import skip the RGSS check, which is right
    /// only when the core is absent.
    func testTheRGSSMaskFollowsTheRPGMakerCore() {
        let core = MkxpCore()
        if core.isInThisBuild {
            XCTAssertTrue(
                core.rgssVersionMask == 3 || core.rgssVersionMask == 7,
                "unexpected RGSS mask \(core.rgssVersionMask)")
        } else {
            XCTAssertEqual(core.rgssVersionMask, 0)
        }
    }

    func testAPsdkFolderAsksForTheCoreOfItsRuby() throws {
        let psdk = try makeDirectory("psdk")
        try Data("RubyVM\n".utf8).write(to: psdk.appendingPathComponent("Game.rb"))

        // The version in each Game.yarb header picks the core: 3.2 is a
        // game compiled on a Mac, 3.3 on Linux, 2.5 a release of 2020.
        for (major, minor, framework) in [
            (3, 2, "Psdk32Core"), (3, 3, "Psdk33Core"), (2, 5, "Psdk25Core"), (3, 0, "Psdk30Core"),
        ] as [(UInt8, UInt8, String)] {
            try Data("YARB".utf8 + [major, 0, 0, 0, minor, 0, 0, 0]).write(
                to: psdk.appendingPathComponent("Game.yarb"))
            let core = try XCTUnwrap(GameCores.core(forGameAt: psdk), framework)
            XCTAssertEqual(core.framework, framework)
            XCTAssertNoThrow(try core.validateGameRoot(psdk) { _ in }, framework)
            // In a 2.5 game, W is the Y button.
            XCTAssertEqual(
                core.defaultKeys(forGameAt: psdk).map(\.label),
                ["Enter", "Escape", "V", major == 2 ? "W" : "B"], framework)
        }

        // No core loads bytecode of Ruby 3.1, so the 3.0 core takes the
        // game and the import refuses it.
        try Data("YARB".utf8 + [3, 0, 0, 0, 1, 0, 0, 0]).write(to: psdk.appendingPathComponent("Game.yarb"))
        let refused = try XCTUnwrap(GameCores.core(forGameAt: psdk))
        XCTAssertEqual(refused.framework, "Psdk30Core")
        XCTAssertThrowsError(try refused.validateGameRoot(psdk) { _ in })

        // A release compiled with --no-yarb runs on any Ruby.
        try FileManager.default.removeItem(at: psdk.appendingPathComponent("Game.yarb"))
        try Data("PSDK_VERSION = 6716\nFile.binread('Data/Scripts.dat')\n".utf8)
            .write(to: psdk.appendingPathComponent("Game.rb"))
        let anyRuby = try XCTUnwrap(GameCores.core(forGameAt: psdk))
        XCTAssertEqual(anyRuby.framework, "Psdk30Core")
        XCTAssertNoThrow(try anyRuby.validateGameRoot(psdk) { _ in })

        let other = psdk.appendingPathComponent("Graphics", isDirectory: true)
        try FileManager.default.createDirectory(at: other, withIntermediateDirectories: true)
        XCTAssertNil(GameCores.core(forGameAt: other))
    }

    func testAnMvOrMzFolderAsksForTheMvmzCore() throws {
        let game = try makeDirectory("mvmz")
        let data = game.appendingPathComponent("data", isDirectory: true)
        try FileManager.default.createDirectory(at: data, withIntermediateDirectories: true)
        try Data("<html>".utf8).write(to: game.appendingPathComponent("index.html"))
        try Data("{}".utf8).write(to: data.appendingPathComponent("System.json"))

        XCTAssertEqual(GameCores.core(forGameAt: game)?.framework, "MvmzCore")
        XCTAssertNil(GameCores.core(forGameAt: data))
    }

    func testA2000Or2003FolderAsksForTheEasyRpgCore() throws {
        let game = try makeDirectory("easyrpg")
        for name in ["RPG_RT.ldb", "RPG_RT.lmt"] {
            try Data().write(to: game.appendingPathComponent(name))
        }

        let core = try XCTUnwrap(GameCores.core(forGameAt: game))
        XCTAssertEqual(core.framework, "EasyRpgCore")
        XCTAssertNil(core.title(at: game))
        XCTAssertTrue(core.usesFolderName)
        XCTAssertEqual(
            core.defaultKeys(forGameAt: game).map(\.label), ["Enter", "Escape", "Z", "Shift"])
    }

    func testARenpyFolderAsksForTheCoreOfItsPython() throws {
        let game = try makeDirectory("renpy")
        for file in ["renpy/__init__.py", "game/script.rpyc", "game/saves/1-1-LT1.save"] {
            let url = game.appendingPathComponent(file)
            try FileManager.default.createDirectory(
                at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try Data().write(to: url)
        }

        let version = game.appendingPathComponent("game/script_version.txt")
        try Data("(6, 99, 14, 3)".utf8).write(to: version)
        XCTAssertEqual(GameCores.core(forGameAt: game)?.framework, "Renpy7Core")
        try Data("(8, 3, 7)".utf8).write(to: version)
        let core = try XCTUnwrap(GameCores.core(forGameAt: game))
        XCTAssertEqual(core.framework, "Renpy8Core")

        try core.prepareImport(of: game)
        XCTAssertTrue(
            FileManager.default.fileExists(atPath: game.appendingPathComponent("saves/1-1-LT1.save").path))
        XCTAssertFalse(FileManager.default.fileExists(atPath: game.appendingPathComponent("game/saves").path))

        let copied = game.appendingPathComponent("game/saves")
        try FileManager.default.createDirectory(at: copied, withIntermediateDirectories: true)
        try Data("newer".utf8).write(to: copied.appendingPathComponent("1-1-LT1.save"))
        try FileManager.default.setAttributes(
            [.posixPermissions: 0o555], ofItemAtPath: game.appendingPathComponent("game").path)
        try core.prepareImport(of: game)
        XCTAssertEqual(
            try String(contentsOf: game.appendingPathComponent("saves/1-1-LT1.save"), encoding: .utf8),
            "newer")
    }

    /// The Files app shows Documents, and the key must stay private.
    func testTheRenpySigningKeyIsNotInDocuments() throws {
        let settings = RenpyCore.all[0].launch(GameContainer(folderName: "renpy"))
        let folder = try XCTUnwrap(settings.first { $0.key == GAMECORE_SETTING_SIGNING_KEY_FOLDER }?.value)

        XCTAssertTrue(folder.hasPrefix("/"))
        XCTAssertFalse(folder.hasPrefix(URL.documentsDirectory.path))
        XCTAssertFalse(folder.hasPrefix(DataDirectory.documentsRootURL.path))
    }

    func testAnRGSSFolderAsksForTheRPGMakerCore() throws {
        let game = try makeDirectory("rgss")
        try Data().write(to: game.appendingPathComponent("Game.rgss3a"))

        XCTAssertEqual(GameCores.core(forGameAt: game)?.framework, "MkxpCore")
    }

    /// An RGSS archive holds the whole game, so the probe marks its folder
    /// and does not extract it.
    func testTheProbeMarksAnRGSSArchiveAndExtractsTheMarkers() throws {
        let use = { (path: String) in
            GameCores.all.map { $0.archiveEntryUse(try! XCTUnwrap(ArchiveEntry(path))) }
        }
        XCTAssertTrue(use("Game/Game.rgssad").contains(.markRoot))
        XCTAssertTrue(use("Game/Game.ini").contains(.extract))
        XCTAssertTrue(use("Game/Data/Scripts.rvdata2").contains(.extract))
        XCTAssertTrue(use("Game/Game.yarb").contains(.extract))
        XCTAssertTrue(use("Game/data/System.json").contains(.extract))
        XCTAssertTrue(use("Game/RPG_RT.LDB").contains(.extract))
        XCTAssertTrue(use("Game/Title/Castle.png").contains(.extract))
        XCTAssertTrue(use("Game/Title/Castle.BMP").contains(.extract))
        XCTAssertEqual(Set(use("Game/Title/Castle.jpg")), [.skip])
        XCTAssertTrue(use("Game/Graphics/Titles/Title.png").contains(.extract))
        XCTAssertTrue(use("Game-1.0-pc/game/script_version.txt").contains(.extract))
        for name in [
            "game/archive.rpa", "game/script.rpa", "game/options.rpa", "renpy/__init__.pyo", "renpy/ast.py",
            "Game.sh",
        ] {
            XCTAssertEqual(Set(use("Game-1.0-pc/\(name)")), [.skip, .makeEmptyFile], name)
        }
        XCTAssertEqual(Set(use("Game/Audio/BGM/Theme.ogg")), [.skip])
    }

    func testTheRefusalNamesTheMissingCore() {
        for core in PsdkCore.all {
            XCTAssertTrue(
                core.notInThisBuildMessage.contains("PSDK core for Ruby \(core.ruby)"),
                core.notInThisBuildMessage)
        }
        XCTAssertTrue(
            MkxpCore().notInThisBuildMessage.contains("RPG Maker XP"),
            MkxpCore().notInThisBuildMessage)
    }

    /// The import error lists what every core accepts, so the words
    /// stay the same as before the cores listed them.
    func testTheJoiPlayRefusalListsTheAcceptedGames() {
        let games = GameCores.all.compactMap(\.joiPlayGames).joined(separator: " and ")
        XCTAssertEqual(games, "RPG Maker XP, VX, VX Ace, and mkxp-z games")
    }

    private func makeDirectory(_ name: String) throws -> URL {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("\(name)-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        addTeardownBlock { try? FileManager.default.removeItem(at: url) }
        return url
    }
}
