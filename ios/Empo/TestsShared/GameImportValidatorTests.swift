// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Mateo M. Additional terms apply: see ADDITIONAL-TERMS.md.

import XCTest

@testable import Empo

final class GameImportValidatorTests: XCTestCase {
    private let scratch = FileManager.default.temporaryDirectory
        .appendingPathComponent("GameImportValidatorTests-\(UUID().uuidString)", isDirectory: true)

    override func setUpWithError() throws {
        try FileManager.default.createDirectory(at: scratch, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: scratch)
    }

    func testALoneWrappedRootTakesTheNameOfThePickedFolder() throws {
        // The Windows release of Edelweiss Chronicles nests the game in
        // `app/`, next to `patcher/`.
        let picked = scratch.appendingPathComponent("Edelweiss Chronicles 1.4", isDirectory: true)
        try makePsdkGame(at: picked.appendingPathComponent("app", isDirectory: true))
        try FileManager.default.createDirectory(
            at: picked.appendingPathComponent("patcher", isDirectory: true),
            withIntermediateDirectories: true
        )

        let choices = try GameImportValidator.importRootChoices(for: picked).choices

        XCTAssertEqual(choices.map(\.title), ["Edelweiss Chronicles 1.4"])
        XCTAssertEqual(choices.map(\.relativePath), ["app"])
    }

    func testTwoRootsKeepTheirFolderNames() throws {
        let picked = scratch.appendingPathComponent("Two Games", isDirectory: true)
        try makePsdkGame(at: picked.appendingPathComponent("first", isDirectory: true))
        try makePsdkGame(at: picked.appendingPathComponent("second", isDirectory: true))

        let titles = try GameImportValidator.importRootChoices(for: picked).choices.map(\.title)

        XCTAssertEqual(titles.sorted(), ["first", "second"])
    }

    func testThePickedGameFolderKeepsItsOwnName() throws {
        let picked = scratch.appendingPathComponent("Edelweiss Chronicles", isDirectory: true)
        try makePsdkGame(at: picked)

        let choices = try GameImportValidator.importRootChoices(for: picked).choices

        XCTAssertEqual(choices.map(\.title), ["Edelweiss Chronicles"])
        XCTAssertEqual(choices.map(\.relativePath), [""])
    }

    /// An RPG Maker game keeps the name it had before Empo learned to
    /// name a lone root after the source. The name becomes the container
    /// folder, and the importer matches an installed game by that folder
    /// (`ImportNameResolution.resolve`). A name that moves between two
    /// Empo versions installs the same game twice.
    func testAnRPGMakerGameKeepsItsFolderName() throws {
        let picked = scratch.appendingPathComponent("Alpha Quest 1.2", isDirectory: true)
        try makeRPGMakerGame(at: picked.appendingPathComponent("Game", isDirectory: true))

        let choices = try GameImportValidator.importRootChoices(for: picked).choices

        XCTAssertEqual(choices.map(\.title), ["Game"])
        XCTAssertEqual(choices.map(\.relativePath), ["Game"])
    }

    func testAnRPGMakerGameStillPrefersItsDeclaredTitle() throws {
        let picked = scratch.appendingPathComponent("Alpha Quest 1.2", isDirectory: true)
        let root = picked.appendingPathComponent("Game", isDirectory: true)
        try makeRPGMakerGame(at: root)
        try Data("[Game]\nTitle=Alpha Quest\n".utf8)
            .write(to: root.appendingPathComponent("Game.ini"))

        let choices = try GameImportValidator.importRootChoices(for: picked).choices

        XCTAssertEqual(choices.map(\.title), ["Alpha Quest"])
    }

    /// The launcher starts the inner game from its own subfolder, so an
    /// import of the inner game alone breaks both games.
    func testAGameInASubfolderOfAnotherGameStaysInIt() throws {
        let picked = scratch.appendingPathComponent("Release", isDirectory: true)
        try makeRPGMakerGame(at: picked, named: "Launcher")
        try makeRPGMakerGame(at: picked.appendingPathComponent("Story", isDirectory: true))

        let choices = try GameImportValidator.importRootChoices(for: picked).choices

        XCTAssertEqual(choices.map(\.relativePath), [""])
    }

    /// An earlier Empo imported both games of this pair, and named the
    /// outer one after its folder. A new import must keep that name to
    /// update the same game.
    func testAWrappedGameWithAnotherGameInItsSubfolderKeepsItsFolderName() throws {
        let picked = scratch.appendingPathComponent("Release", isDirectory: true)
        let app = picked.appendingPathComponent("app", isDirectory: true)
        try makePsdkGame(at: app)
        try makeRPGMakerGame(at: app.appendingPathComponent("Story", isDirectory: true))

        let choices = try GameImportValidator.importRootChoices(for: picked).choices

        XCTAssertEqual(choices.map(\.title), ["app"])
        XCTAssertEqual(choices.map(\.relativePath), ["app"])
    }

    func testAGameInASubfolderOfAnotherGameInAnArchiveStaysInIt() throws {
        let archive = try XCTUnwrap(
            Bundle(for: Self.self).url(forResource: "launcher-with-inner-game", withExtension: "zip"))

        let choices = try GameImportValidator.importRootChoices(for: archive).choices

        XCTAssertEqual(choices.map(\.relativePath), ["Release"])
    }

    func testAGameInASubfolderOfAnotherGameInAnArchiveWithDotPathsStaysInIt() throws {
        let archive = try XCTUnwrap(
            Bundle(for: Self.self).url(
                forResource: "launcher-with-inner-game-dot-paths", withExtension: "zip"))

        let choices = try GameImportValidator.importRootChoices(for: archive).choices

        XCTAssertEqual(choices.map(\.relativePath), ["Release"])
    }

    func testAGameFolderWithTwoSpellingsInAnArchiveIsOneGame() throws {
        let archive = try XCTUnwrap(
            Bundle(for: Self.self).url(
                forResource: "game-with-two-path-spellings", withExtension: "zip"))

        let choices = try GameImportValidator.importRootChoices(for: archive).choices

        XCTAssertEqual(choices.map(\.relativePath), ["Release"])
    }

    func testTheGameRootIsTheShallowestThenTheFirstByPath() throws {
        // The games of each source, and the one that is its root.
        let sources: [(games: [String], root: String)] = [
            (["", "Story"], ""),
            (["b", "a"], "a"),
            (["a/deep", "b"], "b"),
            (["app", "app/Story"], "app"),
            (["z/one", "a/b/two"], "z/one"),
            (["Game 2", "Game 10"], "Game 10"),
            (["a", "B"], "B"),
            (["wrapper/inner/game"], "wrapper/inner/game"),
            (["__MACOSX/a", ".hidden", "z"], "z"),
        ]
        for (index, source) in sources.enumerated() {
            let picked = scratch.appendingPathComponent("Source \(index)", isDirectory: true)
            for game in source.games {
                try makeRPGMakerGame(at: picked.appendingPathComponent(game, isDirectory: true))
            }

            let root = try XCTUnwrap(GameImportValidator.locateGameRoot(in: picked))

            XCTAssertEqual(
                root.standardizedFileURL.path,
                picked.appendingPathComponent(source.root).standardizedFileURL.path,
                "\(source.games)")
        }
    }

    func testALinkToAGameIsNotTheGameRoot() throws {
        let picked = scratch.appendingPathComponent("Release", isDirectory: true)
        let game = picked.appendingPathComponent("z/game", isDirectory: true)
        try makeRPGMakerGame(at: game)
        try FileManager.default.createSymbolicLink(
            at: picked.appendingPathComponent("a"), withDestinationURL: game)

        let root = try XCTUnwrap(GameImportValidator.locateGameRoot(in: picked))

        XCTAssertEqual(root.standardizedFileURL.path, game.standardizedFileURL.path)
    }

    func testTheSearchForTheGameRootDoesNotOpenTheFoldersOfTheGame() throws {
        for folderCount in [1, 40] {
            let picked = scratch.appendingPathComponent("Release \(folderCount)", isDirectory: true)
            let game = picked.appendingPathComponent("app", isDirectory: true)
            try makeRPGMakerGame(at: game)
            try makeFolders(folderCount, in: game)
            let fm = ListingFileManager()

            XCTAssertNotNil(GameImportValidator.locateGameRoot(in: picked, fm: fm))

            XCTAssertEqual(fm.listedFolders, ["Release \(folderCount)", "app"])
        }
    }

    func testASourceWithoutAGameIsSearchedInFull() throws {
        let picked = scratch.appendingPathComponent("Pictures", isDirectory: true)
        try makeFolders(5, in: picked)
        let fm = ListingFileManager()

        XCTAssertNil(GameImportValidator.locateGameRoot(in: picked, fm: fm))

        XCTAssertEqual(
            fm.listedFolders,
            ["Pictures", "Folder 0", "Folder 1", "Folder 2", "Folder 3", "Folder 4"])
    }

    func testADesktopMVReleaseImportsItsWwwFolderWithTheGameTitle() throws {
        let picked = scratch.appendingPathComponent("Desktop Release 1.0", isDirectory: true)
        let www = picked.appendingPathComponent("www", isDirectory: true)
        try FileManager.default.createDirectory(
            at: www.appendingPathComponent("data", isDirectory: true), withIntermediateDirectories: true)
        try Data("MZ".utf8).write(to: picked.appendingPathComponent("Game.exe"))
        try Data("<html>".utf8).write(to: www.appendingPathComponent("index.html"))
        try Data(#"{"gameTitle":"Desktop Release"}"#.utf8)
            .write(to: www.appendingPathComponent("data/System.json"))

        let choices = try GameImportValidator.importRootChoices(for: picked).choices

        XCTAssertEqual(choices.map(\.title), ["Desktop Release"])
        XCTAssertEqual(choices.map(\.relativePath), ["www"])
        XCTAssertNoThrow(try GameImportValidator.validate(picked))
    }

    func testADesktopMVReleaseCopiesTheFilesNextToItsWwwFolder() throws {
        let fm = FileManager.default
        let release = scratch.appendingPathComponent("Release 3.0", isDirectory: true)
        let www = try makeMVGame(at: release.appendingPathComponent("www", isDirectory: true))
        try Data(#"{"main":"index.html"}"#.utf8).write(to: www.appendingPathComponent("package.json"))
        try Data(#"{"main":"www/index.html"}"#.utf8).write(to: release.appendingPathComponent("package.json"))
        try Data("en".utf8).write(to: release.appendingPathComponent("lng.txt"))
        for runtimeFile in ["game.exe", "nw.dll", "resources.pak", "snapshot_blob.bin", "icudtl.dat"] {
            try Data("runtime".utf8).write(to: release.appendingPathComponent(runtimeFile))
        }
        try fm.createDirectory(
            at: release.appendingPathComponent("locales", isDirectory: true),
            withIntermediateDirectories: true)
        try fm.setAttributes([.posixPermissions: 0o555], ofItemAtPath: www.path)

        try XCTUnwrap(GameCores.core(forGameAt: www)).prepareImport(of: www)

        XCTAssertEqual(
            try fm.contentsOfDirectory(atPath: www.path).sorted(),
            ["data", "index.html", "lng.txt", "package.json"])
        XCTAssertEqual(try String(contentsOf: www.appendingPathComponent("lng.txt"), encoding: .utf8), "en")
        XCTAssertEqual(
            try String(contentsOf: www.appendingPathComponent("package.json"), encoding: .utf8),
            #"{"main":"index.html"}"#)
    }

    func testAnMVGameInAFolderThatDoesNotStartItGetsNoFiles() throws {
        let folder = scratch.appendingPathComponent("Downloads", isDirectory: true)
        let game = try makeMVGame(at: folder.appendingPathComponent("www", isDirectory: true))
        try Data("read me".utf8).write(to: folder.appendingPathComponent("readme.txt"))

        try XCTUnwrap(GameCores.core(forGameAt: game)).prepareImport(of: game)

        XCTAssertEqual(
            try FileManager.default.contentsOfDirectory(atPath: game.path).sorted(), ["data", "index.html"])
    }

    /// The engine reads `mkxp.json` as JSON5, so the import reads it the
    /// same way. This game has no INI file, and only `customScript` names
    /// its scripts.
    func testAGameWhoseMkxpJsonHasCommentsIsAccepted() throws {
        let picked = scratch.appendingPathComponent("Commented Config", isDirectory: true)
        try FileManager.default.createDirectory(at: picked, withIntermediateDirectories: true)
        try Data("rgss_main { }\n".utf8).write(to: picked.appendingPathComponent("main.rb"))
        try Data("{\n  // The first script\n  \"customScript\": \"main.rb\",\n}\n".utf8)
            .write(to: picked.appendingPathComponent("mkxp.json"))

        let choices = try GameImportValidator.importRootChoices(for: picked).choices

        XCTAssertEqual(choices.map(\.relativePath), [""])
        XCTAssertNoThrow(try GameImportValidator.validate(picked))
    }

    private func makeFolders(_ count: Int, in url: URL) throws {
        for index in 0..<count {
            try FileManager.default.createDirectory(
                at: url.appendingPathComponent("Folder \(index)", isDirectory: true),
                withIntermediateDirectories: true)
        }
    }

    private func makeMVGame(at url: URL) throws -> URL {
        try FileManager.default.createDirectory(
            at: url.appendingPathComponent("data", isDirectory: true), withIntermediateDirectories: true)
        try Data("<html>".utf8).write(to: url.appendingPathComponent("index.html"))
        try Data("{}".utf8).write(to: url.appendingPathComponent("data/System.json"))
        return url
    }

    /// An RGSS archive is proof enough for `validate`, and RGSS1 runs on
    /// every core build, so the mask check passes either way.
    private func makeRPGMakerGame(at url: URL, named name: String = "Game") throws {
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        try Data("RGSSAD".utf8).write(to: url.appendingPathComponent("\(name).rgssad"))
    }

    /// The PSDK core takes a Game.rb next to a Game.yarb that Ruby 3.0
    /// compiled: YARB, then major version 3 and minor version 0.
    private func makePsdkGame(at url: URL) throws {
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        try Data("RubyVM\n".utf8).write(to: url.appendingPathComponent("Game.rb"))
        try (Data("YARB".utf8) + Data([3, 0, 0, 0, 0, 0, 0, 0]))
            .write(to: url.appendingPathComponent("Game.yarb"))
    }
}

/// Records the name of each folder that a caller lists.
private final class ListingFileManager: FileManager {
    private(set) var listedFolders: Set<String> = []

    override func contentsOfDirectory(atPath path: String) throws -> [String] {
        listedFolders.insert((path as NSString).lastPathComponent)
        return try super.contentsOfDirectory(atPath: path)
    }
}
