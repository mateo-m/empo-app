// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Mateo M. Additional terms apply: see ADDITIONAL-TERMS.md.

import Foundation
import XCTest

@testable import GameProbe

final class EasyRpgGameTests: XCTestCase {

    private var root: URL!

    override func setUpWithError() throws {
        root = URL(fileURLWithPath: NSTemporaryDirectory())
            .appendingPathComponent("easyrpg-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: root)
    }

    private func write(_ name: String, _ bytes: [UInt8]) throws {
        try Data(bytes).write(to: root.appendingPathComponent(name))
    }

    /// A database with one large chunk before the system chunk, whose
    /// length takes two bytes.
    private func database(system: [UInt8]) -> [UInt8] {
        [11] + Array("LcfDataBase".utf8)
            + [0x0B, 0x81, 0x48] + [UInt8](repeating: 7, count: 200)
            + [0x16, UInt8(system.count)] + system
    }

    func testAFolderWithADatabaseAndAMapListIsAGame() throws {
        try write("RPG_RT.ldb", [])
        XCTAssertFalse(EasyRpgGame.isGameRoot(root))
        try write("rpg_rt.LMT", [])
        XCTAssertTrue(EasyRpgGame.isGameRoot(root))
    }

    func testTheTitleComesFromTheIniInItsOwnEncoding() throws {
        guard let ini = "[RPG_RT]\r\nGameTitle=ゆめにっき\r\nMapEditMode=2".data(using: .shiftJIS) else {
            try skipOrFail("Shift-JIS encoding is unavailable on this platform")
        }
        try write("RPG_RT.INI", Array(ini))
        XCTAssertEqual(EasyRpgGame.title(at: root), "ゆめにっき")
    }

    #if canImport(Darwin)
    func testTheTitleUsesTheCodePageThatTheIniNames() throws {
        let ini = try XCTUnwrap(
            "[RPG_RT]\r\nGameTitle=Ёлка\r\n[EasyRPG]\r\nEncoding=1251".data(using: .windowsCP1251))
        try write("RPG_RT.ini", Array(ini))
        XCTAssertEqual(EasyRpgGame.title(at: root), "Ёлка")

        try write("RPG_RT.ini", Array("[RPG_RT]\nGameTitle=Ёлка\n[EasyRPG]\nEncoding=1251".utf8))
        XCTAssertEqual(EasyRpgGame.title(at: root), "Ёлка")

        // These bytes of 小猫 are also valid UTF-8.
        let chinese: [UInt8] = [0xD0, 0xA1, 0xC3, 0xA8]
        try write("RPG_RT.ini", Array("[EasyRPG]\nEncoding=936\n[RPG_RT]\nGameTitle=".utf8) + chinese)
        XCTAssertEqual(EasyRpgGame.title(at: root), "小猫")

        // 猫 alone is also è.
        for prefix in ["", "Dark"] {
            try write(
                "RPG_RT.ini",
                Array("[EasyRPG]\nEncoding=936\n[RPG_RT]\nGameTitle=\(prefix)".utf8) + chinese.suffix(2))
            XCTAssertEqual(EasyRpgGame.title(at: root), "\(prefix)猫")
        }

        try write("RPG_RT.ldb", database(system: [0x11, 6] + Array("Dark".utf8) + chinese.suffix(2) + [0]))
        try FileManager.default.createDirectory(
            at: root.appendingPathComponent("Title"), withIntermediateDirectories: true)
        try write("Title/Dark猫.png", [])
        XCTAssertEqual(EasyRpgGame.titlePicture(at: root)?.lastPathComponent, "Dark猫.png")
    }

    func testAUtf8TitleStaysWhenTheGameNamesAnEastAsianCodePage() throws {
        for title in ["Poke\u{301}mon", "Été", "Hero’s Quest", "Ёлка", "勇者"] {
            for codePage in [932, 936, 949, 950] {
                try write(
                    "RPG_RT.ini",
                    Array("[RPG_RT]\nGameTitle=\(title)\n[EasyRPG]\nEncoding=\(codePage)".utf8))
                XCTAssertEqual(EasyRpgGame.title(at: root), title, "code page \(codePage)")
            }
        }
    }

    func testTheMenuWordsTellTheEncodingOfTheTitle() throws {
        // The fields of Save, Quit, New Game and Weapon in liblcf.
        let fields: [UInt8] = [0x6E, 0x70, 0x72, 0x88]
        for (codePage, title, words) in [
            (932, "勇者", ["セーブ", "終了", "ニューゲーム", "武器"]),
            (1251, "Ёлка", ["Сохранить", "Выход", "Новая игра", "Оружие"]),
            (936, "小猫", ["保存", "退出", "新游戏", "武器"]),
            (949, "한국어", ["저장", "종료", "새로운 게임", "무기"]),
            (1252, "Märchen", ["Speichern", "Beenden", "Rüstung", "Zubehör"]),
            (1252, "El niño", ["Guardar", "Salir", "Técnicas", "Sí"]),
            (1250, "Książę", ["Zapisz", "Wyjście", "Nowa gra", "Broń"]),
        ] as [(UInt32, String, [String])] {
            let encoding = String.Encoding(
                rawValue: CFStringConvertEncodingToNSStringEncoding(
                    CFStringConvertWindowsCodepageToEncoding(codePage)))
            var terms: [UInt8] = []
            for (field, word) in zip(fields, words) {
                let bytes = try XCTUnwrap(word.data(using: encoding))
                // A number above 0x7F takes two bytes.
                terms += field > 0x7F ? [0x81, field & 0x7F] : [field]
                terms += [UInt8(bytes.count)] + bytes
            }
            try write(
                "RPG_RT.ldb", [11] + Array("LcfDataBase".utf8) + [0x15, UInt8(terms.count)] + terms)
            try write(
                "RPG_RT.ini", Array(try XCTUnwrap("[RPG_RT]\nGameTitle=\(title)".data(using: encoding))))
            XCTAssertEqual(EasyRpgGame.title(at: root), title)
        }
    }
    #endif

    func testTheDatabaseTellsTheMakerVersion() throws {
        try write("RPG_RT.ldb", database(system: [0x0B, 1, 0x41, 0]))
        XCTAssertFalse(EasyRpgGame.is2003(at: root))
        // 2003 is 0x8F 0x53 in groups of seven bits.
        try write("RPG_RT.ldb", database(system: [0x0A, 2, 0x8F, 0x53, 0]))
        XCTAssertTrue(EasyRpgGame.is2003(at: root))
    }

    func testTheTitlePictureIsTheOneTheDatabaseNames() throws {
        try write("RPG_RT.ldb", database(system: [0x11, 6] + Array("Castle".utf8) + [0]))
        XCTAssertNil(EasyRpgGame.titlePicture(at: root))
        try FileManager.default.createDirectory(
            at: root.appendingPathComponent("title"), withIntermediateDirectories: true)
        try write("title/Book.png", [])
        try write("title/CASTLE.PNG", [])
        XCTAssertEqual(EasyRpgGame.titlePicture(at: root)?.lastPathComponent, "CASTLE.PNG")
        try write("title/castle.bmp", [])
        XCTAssertEqual(EasyRpgGame.titlePicture(at: root)?.lastPathComponent, "castle.bmp")
    }

    func testAGameNeedsTheRTPOfItsVersionWhenItLacksAFileItNames() throws {
        // The title picture, the title music and the cursor sound.
        let names: [UInt8] =
            [0x11, 4] + Array("Hero".utf8) + [0x1F, 8, 1, 5] + Array("(OFF)".utf8) + [0]
            + [0x29, 10, 1, 7] + Array("Cursor1".utf8) + [0]
        try write("RPG_RT.ldb", database(system: names + [0]))
        XCTAssertEqual(EasyRpgGame.missingRTP(at: root), .rpg2000)
        try write("RPG_RT.ldb", database(system: [0x0A, 2, 0x8F, 0x53] + names + [0]))
        XCTAssertEqual(EasyRpgGame.missingRTP(at: root), .rpg2003)

        for folder in ["Title", "sound"] {
            try FileManager.default.createDirectory(
                at: root.appendingPathComponent(folder), withIntermediateDirectories: true)
        }
        try write("Title/HERO.xyz", [])
        XCTAssertEqual(EasyRpgGame.missingRTP(at: root), .rpg2003)
        try write("sound/cursor1.wav", [])
        XCTAssertNil(EasyRpgGame.missingRTP(at: root))
    }

    func testAGameThatSaysItHasTheRTPFilesNeedsNone() throws {
        try write("RPG_RT.ldb", database(system: [0x11, 4] + Array("Hero".utf8) + [0]))
        try write("RPG_RT.ini", Array("[RPG_RT]\r\nFullPackageFlag=1\r\n".utf8))
        XCTAssertNil(EasyRpgGame.missingRTP(at: root))
    }

    func testABrokenDatabaseHasNoAnswers() throws {
        for bytes: [UInt8] in [
            [], [11], [0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF], Array(database(system: [0x0A, 9, 1]).dropLast()),
        ] {
            try write("RPG_RT.ldb", bytes)
            XCTAssertFalse(EasyRpgGame.is2003(at: root))
            XCTAssertNil(EasyRpgGame.titlePicture(at: root))
            XCTAssertNil(EasyRpgGame.missingRTP(at: root))
        }
    }

    func testAnRPGMakerXPFolderIsNotAnEasyRpgGame() throws {
        try write("Game.ini", Array("[Game]".utf8))
        XCTAssertFalse(EasyRpgGame.isGameRoot(root))
    }
}
