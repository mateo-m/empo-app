// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Mateo M. Additional terms apply: see ADDITIONAL-TERMS.md.

import Foundation
import XCTest

@testable import GameProbe

final class DirectoryNameMatchTests: XCTestCase {

    func testExactMatchWinsOverCaseVariants() {
        XCTAssertEqual(
            DirectoryNameMatch.preferringExisting("reborn", among: ["Reborn", "reborn"]),
            "reborn")
    }

    func testFirstCaseInsensitiveMatchInSortedOrder() {
        // "REBORN" < "reborn" in String sort, so the uppercase
        // variant wins deterministically.
        XCTAssertEqual(
            DirectoryNameMatch.preferringExisting("Reborn", among: ["reborn", "REBORN"]),
            "REBORN")
        XCTAssertEqual(
            DirectoryNameMatch.preferringExisting("Reborn", among: ["REBORN", "reborn"]),
            "REBORN")
    }

    func testNoMatchReturnsInputUnchanged() {
        XCTAssertEqual(
            DirectoryNameMatch.preferringExisting("Uranium", among: ["Reborn", "Rejuvenation"]),
            "Uranium")
    }

    func testEmptyListReturnsInput() {
        XCTAssertEqual(DirectoryNameMatch.preferringExisting("Reborn", among: []), "Reborn")
    }

    func testLegacyMojibakeDirectoryIsReused() throws {
        guard DirectoryNameMatch.legacyMojibakeRendering(of: "Pokémon Empyrean") != nil else {
            try skipOrFail("Legacy encodings are unavailable on this platform")
        }
        // An install from the Shift-JIS-first decode era stored
        // saves under the mojibake name. The corrected title must
        // keep resolving to that directory.
        XCTAssertEqual(
            DirectoryNameMatch.preferringExisting(
                "Pokémon Empyrean", among: ["Pok駑on Empyrean", "Reborn"]),
            "Pok駑on Empyrean")
    }

    func testWindows1252ReadingOfAChineseTitleIsReused() throws {
        guard Data.gb18030 != nil else {
            try skipOrFail("GB 18030 encoding is unavailable on this platform")
        }
        XCTAssertEqual(
            DirectoryNameMatch.preferringExisting("黑暗灵魂2冷狐版", among: ["ºÚ°µÁé»ê2Àäºü°æ"]),
            "ºÚ°µÁé»ê2Àäºü°æ")
    }

    func testLatin1ReadingOfAChineseTitleIsReused() throws {
        guard Data.gb18030 != nil else {
            try skipOrFail("GB 18030 encoding is unavailable on this platform")
        }
        XCTAssertEqual(
            DirectoryNameMatch.preferringExisting("女神异闻录", among: ["Å®ÉñÒìÎÅÂ¼"]), "Å®ÉñÒìÎÅÂ¼")
    }

    // The old folder name is the mojibake cut to the folder name limit.
    func testCutReadingOfALongChineseTitleIsReused() throws {
        guard Data.gb18030 != nil else {
            try skipOrFail("GB 18030 encoding is unavailable on this platform")
        }
        let title = String(repeating: "黑暗灵魂", count: 8)
        let folder = GameFolderName.sanitize(String(repeating: "ºÚ°µÁé»ê", count: 8))
        XCTAssertEqual(DirectoryNameMatch.preferringExisting(title, among: [folder]), folder)
    }

    // Cut to the folder name limit, the title ends in 黑暗 alone, which
    // Shift-JIS reads as half-width kana. Only the whole title gives the
    // old name of its save folder.
    func testCutTitleFindsTheOldFolderOfTheWholeTitle() throws {
        guard Data.gb18030 != nil else {
            try skipOrFail("GB 18030 encoding is unavailable on this platform")
        }
        let title = String(repeating: "黑暗", count: 30) + "魂"
        let folder = GameFolderName.sanitize(String(repeating: "ºÚ°µ", count: 30) + "»ê")
        let name = GameFolderName.sanitize(title)
        XCTAssertEqual(DirectoryNameMatch.preferringExisting(name, among: [folder], title: title), folder)
        XCTAssertEqual(DirectoryNameMatch.preferringExisting(name, among: [folder]), name)
    }

    // GB 18030 reads these Big5 bytes, and GBK has the same two bytes.
    func testLatin1ReadingOfABig5TitleIsReused() throws {
        guard Data.gb18030 != nil else {
            try skipOrFail("GB 18030 encoding is unavailable on this platform")
        }
        XCTAssertEqual(DirectoryNameMatch.preferringExisting("︗沮遏", among: ["¦ì¾Ú¶ô"]), "¦ì¾Ú¶ô")
    }

    func testJapaneseNamesHaveNoMojibakeRendering() {
        XCTAssertNil(DirectoryNameMatch.legacyMojibakeRendering(of: "ポケットモンスター"))
        XCTAssertNil(DirectoryNameMatch.legacyMojibakeRendering(of: "ﾓﾝｽﾀｰ"))
        XCTAssertNil(DirectoryNameMatch.legacyMojibakeRendering(of: "勇者"))
    }

    func testCorrectDirectoryWinsOverMojibakeVariant() {
        XCTAssertEqual(
            DirectoryNameMatch.preferringExisting(
                "Pokémon Empyrean", among: ["Pok駑on Empyrean", "Pokémon Empyrean"]),
            "Pokémon Empyrean")
    }

    func testASCIINamesHaveNoMojibakeRendering() {
        XCTAssertNil(DirectoryNameMatch.legacyMojibakeRendering(of: "Reborn"))
    }
}
