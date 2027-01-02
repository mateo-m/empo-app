// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Mateo M. Additional terms apply: see ADDITIONAL-TERMS.md.

import Foundation
import XCTest

@testable import GameProbe

final class DataLooseTextTests: XCTestCase {

    func testValidUTF8PassesThrough() {
        let text = "Pokémon Uranium 🎮"
        XCTAssertEqual(Data(text.utf8).decodeAsLooseText(), text)
    }

    func testShiftJISBytesDecodeCorrectly() throws {
        let title = "ポケットモンスター"
        guard let sjis = title.data(using: .shiftJIS) else {
            try skipOrFail("Shift-JIS encoding is unavailable on this platform")
        }
        // The fixture must not be valid UTF-8, or the test would
        // exercise the wrong branch.
        XCTAssertNil(String(data: sjis, encoding: .utf8))
        XCTAssertEqual(sjis.decodeAsLooseText(), title)
    }

    func testWindows1252AccentsDecodeCorrectly() throws {
        // "é" (0xE9) followed by "m" (0x6D) is also one valid
        // Shift-JIS kanji (駑). The Western decode must win here.
        let title = "Pokémon Empyrean"
        guard let cp1252 = title.data(using: .windowsCP1252) else {
            try skipOrFail("Windows-1252 encoding is unavailable on this platform")
        }
        XCTAssertNil(String(data: cp1252, encoding: .utf8))
        XCTAssertNotNil(String(data: cp1252, encoding: .shiftJIS))
        XCTAssertEqual(cp1252.decodeAsLooseText(), title)
    }

    func testWindows1252FullINIDecodesCorrectly() throws {
        let ini =
            "[Game]\r\nLibrary=RGSS104E.dll\r\nScripts=Data\\Scripts.rxdata\r\nTitle=Pokémon Empyrean\r\n"
        guard let cp1252 = ini.data(using: .windowsCP1252) else {
            try skipOrFail("Windows-1252 encoding is unavailable on this platform")
        }
        XCTAssertEqual(cp1252.decodeAsLooseText(), ini)
    }

    func testShiftJISFullINIStillDecodesAsShiftJIS() throws {
        // Kana in the title marks the file as Japanese even though
        // most of its bytes are ASCII.
        let ini = "[Game]\r\nLibrary=RGSS102J.dll\r\nTitle=ポケットモンスター\r\n"
        guard let sjis = ini.data(using: .shiftJIS) else {
            try skipOrFail("Shift-JIS encoding is unavailable on this platform")
        }
        XCTAssertEqual(sjis.decodeAsLooseText(), ini)
    }

    func testHalfWidthKanaRunDecodesAsShiftJIS() throws {
        let title = "ﾎﾟｹｯﾄ"
        guard let sjis = title.data(using: .shiftJIS) else {
            try skipOrFail("Shift-JIS encoding is unavailable on this platform")
        }
        XCTAssertNil(String(data: sjis, encoding: .utf8))
        XCTAssertEqual(sjis.decodeAsLooseText(), title)
    }

    // Each GBK letter is two high bytes, and Windows-1252 reads each
    // byte as a Latin character: 黑暗灵魂 became "ºÚ°µÁé»ê".
    func testGBKTitleDecodesAsChinese() throws {
        guard Data.gb18030 != nil else {
            try skipOrFail("GB 18030 encoding is unavailable on this platform")
        }
        let gbk = Data([
            0xBA, 0xDA, 0xB0, 0xB5, 0xC1, 0xE9, 0xBB, 0xEA, 0x32, 0xC0, 0xE4, 0xBA, 0xFC, 0xB0, 0xE6,
        ])
        XCTAssertEqual(gbk.decodeAsLooseText(), "黑暗灵魂2冷狐版")
    }

    // An even run of half-width kana also pairs as GB 2312 letters:
    // ｹﾞｰﾑ is 罐把 in GBK.
    func testHalfWidthKanaTitleStaysJapanese() throws {
        let title = "ｹﾞｰﾑ"
        guard let sjis = title.data(using: .shiftJIS) else {
            try skipOrFail("Shift-JIS encoding is unavailable on this platform")
        }
        XCTAssertEqual(sjis.decodeAsLooseText(), title)
    }

    // Half-width marks between short kana runs pair as GB 2312 too:
    // ｢ｱｲ｣ is ⒈玻 in GBK.
    func testHalfWidthKanaTitleWithMarksStaysJapanese() throws {
        for title in ["｢ｱｲ｣", "ｱｲ･ｳｴ･"] {
            guard let sjis = title.data(using: .shiftJIS) else {
                try skipOrFail("Shift-JIS encoding is unavailable on this platform")
            }
            XCTAssertEqual(sjis.decodeAsLooseText(), title)
        }
    }

    func testWestern1252TitleWithAccentsInARowStaysWestern() throws {
        let title = "Süße Träume"
        guard let cp1252 = title.data(using: .windowsCP1252) else {
            try skipOrFail("Windows-1252 encoding is unavailable on this platform")
        }
        XCTAssertEqual(cp1252.decodeAsLooseText(), title)
    }

    // "…" and the no-break space are 0x85 and 0xA0 in Windows-1252,
    // below every GB 2312 byte, so a run of them stays Western.
    func testWestern1252PunctuationRunsStayWestern() throws {
        for title in ["Dreams…………", "Café\u{A0}«\u{A0}Noir\u{A0}»", "Jäääär"] {
            guard let cp1252 = title.data(using: .windowsCP1252) else {
                try skipOrFail("Windows-1252 encoding is unavailable on this platform")
            }
            XCTAssertEqual(cp1252.decodeAsLooseText(), title)
        }
    }

    // Shift-JIS cannot read 0xFC, and Windows-1252 gives "×", which is
    // no letter. GB 18030 reads the bytes too, as 黮 and 譙.
    func testWestern1252TitleThatShiftJISCannotReadStaysLatin1() throws {
        for title in ["Müller×Schmidt", "Ürün×Über"] {
            guard let cp1252 = title.data(using: .windowsCP1252) else {
                try skipOrFail("Windows-1252 encoding is unavailable on this platform")
            }
            XCTAssertEqual(cp1252.decodeAsLooseText(), title)
        }
    }

    func testWindows1252INIWithADashCommentKeepsItsTitle() throws {
        let ini = "; ————————————\r\n[Game]\r\nTitle=Pokémon Empyrean\r\n"
        guard let cp1252 = ini.data(using: .windowsCP1252) else {
            try skipOrFail("Windows-1252 encoding is unavailable on this platform")
        }
        XCTAssertEqual(cp1252.decodeAsLooseText(), ini)
    }

    func testArbitraryHighBytesNeverDecodeToNil() {
        // 0xFF is invalid as UTF-8 here and invalid as a Shift-JIS
        // lead byte. The Latin-1 fallback maps every byte.
        let junk = Data([0xFF, 0x00, 0x81, 0xAD, 0xFE])
        XCTAssertNotNil(junk.decodeAsLooseText())

        let everyByte = Data((0...255).map { UInt8($0) })
        XCTAssertNotNil(everyByte.decodeAsLooseText())
    }
}
