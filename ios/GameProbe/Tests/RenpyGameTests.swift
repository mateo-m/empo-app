// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Mateo M. Additional terms apply: see ADDITIONAL-TERMS.md.

import Foundation
import XCTest

@testable import GameProbe

final class RenpyGameTests: XCTestCase {

    private var root: URL!

    override func setUpWithError() throws {
        root = URL(fileURLWithPath: NSTemporaryDirectory())
            .appendingPathComponent("renpy-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: root)
    }

    private func write(_ name: String, _ text: String = "") throws {
        let file = root.appendingPathComponent(name)
        try FileManager.default.createDirectory(
            at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(text.utf8).write(to: file)
    }

    func testAGameFolderHoldsTheEngineAndTheGame() throws {
        try write("renpy/__init__.pyo")
        XCTAssertFalse(RenpyGame.isGameRoot(root), "the engine alone is not a game")
        try write("game/script.rpyc")
        XCTAssertTrue(RenpyGame.isGameRoot(root))
        XCTAssertFalse(RenpyGame.isGameRoot(root.appendingPathComponent("game")))
    }

    func testAFolderNamedGameAloneIsNotARenpyGame() throws {
        try write("game/script.txt")
        XCTAssertFalse(RenpyGame.isGameRoot(root))
    }

    func testTheVersionOfTheReleaseTellsThePython() throws {
        try write("renpy/__init__.pyc")
        XCTAssertFalse(RenpyGame.usesPython2(root))
        try write("renpy/__init__.pyo")
        XCTAssertTrue(RenpyGame.usesPython2(root))
        try write("game/script_version.txt", "(7, 4, 11)")
        XCTAssertTrue(RenpyGame.usesPython2(root))
        try write("game/script_version.txt", "(8, 6, 2)")
        XCTAssertFalse(RenpyGame.usesPython2(root))
    }

    func testAnUpdateFromPython2ToPython3ChangesThePython() throws {
        try write("renpy/__init__.pyo")
        try write("game/script_version.txt", "(7, 4, 11)")
        try write("renpy/__pycache__/__init__.cpython-312.pyc")
        XCTAssertFalse(RenpyGame.usesPython2(root))
    }

    func testTheTitleIsTheOneInTheOptions() throws {
        try write("TheQuestion.py")
        try write("game/options.rpy", "## Name\n\ndefine config.name = _(\"The \\\"Real\\\" Question\")\n")
        XCTAssertEqual(RenpyGame.title(at: root), #"The "Real" Question"#)
        try write("game/options.rpy", "init -1 python hide:\n    config.name = 'Old Game'\n")
        XCTAssertEqual(RenpyGame.title(at: root), "Old Game")
        try write("game/options.rpy", #"define config.name = "Caf\u00e9\nNo\xebl \U0001f600 C:\\new""#)
        XCTAssertEqual(RenpyGame.title(at: root), #"Café Noël 😀 C:\new"#)
        for options in [#"config.name = u"Rock\Metal""#, #"define config.name = _(u'Rock\Metal')"#] {
            try write("game/options.rpy", options)
            XCTAssertEqual(RenpyGame.title(at: root), #"Rock\Metal"#)
        }
    }

    func testACompiledGameHasTheNameOfItsProgram() throws {
        XCTAssertNil(RenpyGame.title(at: root))
        try write("Eliza-32.exe")
        try write("Eliza.exe")
        try write("renpy.py")
        try write("game/options.rpyc")
        XCTAssertEqual(RenpyGame.title(at: root), "Eliza")
    }

    func testTheProgramsOfTheEngineAreNotTheTitle() throws {
        for name in ["renpy.py", "renpy.sh", "renpy-32.exe", "renpy.exe"] {
            try write(name)
        }
        XCTAssertNil(RenpyGame.title(at: root))
        try write("renpy-adventure.sh")
        XCTAssertEqual(RenpyGame.title(at: root), "renpy-adventure")
    }

    func testTheTitlePictureIsTheMainMenuThenTheIcon() throws {
        XCTAssertNil(RenpyGame.titlePicture(at: root))
        try write("game/gui/window_icon.png")
        XCTAssertEqual(RenpyGame.titlePicture(at: root)?.lastPathComponent, "window_icon.png")
        try write("game/gui/main_menu.png")
        XCTAssertEqual(RenpyGame.titlePicture(at: root)?.lastPathComponent, "main_menu.png")
    }

    /// A script such as `game/save.rpyc` has the name of a save. An
    /// update keeps the old copy of each save, so with the `game` folder
    /// among them it would change nothing.
    func testOnlyTheSavesFolderHoldsSaves() throws {
        try write("renpy/__init__.py")
        try write("game/save.rpyc")
        try write("saves/1-1-LT1.save")
        XCTAssertEqual(PortableGameSaves.entryNames(atGameRoot: root), ["saves"])
    }
}
