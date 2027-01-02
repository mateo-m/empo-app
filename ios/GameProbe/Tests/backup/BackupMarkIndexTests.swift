import Foundation
import XCTest

@testable import GameProbe

/// `BackupMarkIndex` against the plain rule of 3.6. A file it loses is
/// a save that no backup holds.
final class BackupMarkIndexTests: XCTestCase {

    private func ruleCovers(_ marks: [String], _ path: String) -> Bool {
        marks.contains { BackupSetRules.mark($0, covers: path) }
    }

    /// `String` finds the composed and the decomposed form of a mark equal.
    private func bytes(of marks: [String]) -> [[UInt8]] {
        marks.map { Array($0.utf8) }.sorted { $0.lexicographicallyPrecedes($1) }
    }

    private func assertSameAnswer(
        _ marks: [String], _ paths: [String], file: StaticString = #filePath, line: UInt = #line
    ) {
        let index = BackupMarkIndex(marks)
        for path in paths {
            let covering = marks.filter { BackupSetRules.mark($0, covers: path) }
            if index.covers(path) != !covering.isEmpty
                || bytes(of: index.marks(covering: path)) != bytes(of: covering)
            {
                XCTFail(
                    "\(marks.debugDescription) on \(path.debugDescription): the rule says "
                        + covering.debugDescription, file: file, line: line)
            }
        }
    }

    func testEveryPairOfTrickyPathsGetsTheAnswerOfTheRule() {
        let paths = [
            "", "/", "//", "Game", "game", "GAME/", "/Game", "Game//a", "Game/a", "/game/A/",
            "Game/a/b", "Game/ab", "Game/a b", "Game/Dat", "Game/Data", "Game/Data/x", "Game/Data2",
            "Game/STRASSE", "Game/straße", "Game/STRAẞE/x", "Game/I", "Game/i", "Game/İ", "Game/ı",
            "Game/i\u{307}", "Game/\u{e9}", "Game/e\u{301}", "Game/É/x", "Game/E\u{301}/x", "Game/e",
            "Game/K", "Game/\u{212A}", "Game/\u{212A}/x", "Game/ﬁ", "Game/FI", "Game/Σ", "Game/ς",
            "Game/ポ", "Game/ホ\u{309A}", "Game/ﾎﾟ", "Game/aＳ", "Game/ǎ", "Game/a\u{30C}",
            "Game/\u{1F80}\u{301}", "Game/\u{1F84}", "Game/\u{10400}", "Game/\u{10428}",
            "Game/\u{301}a", "Game/a\r\nb", "Game/A\r\nB", "Game/.", "Game/..",
        ]
        for mark in paths { assertSameAnswer([mark], paths) }
        assertSameAnswer(paths.filter { $0.contains("/") && $0.count > 6 }, paths)
    }

    func testTheComposedAndTheDecomposedFormOfAMarkBothCount() {
        // On Apple platforms only the decomposed form covers the path.
        let composed = "Game/\u{1FB3}"
        let decomposed = "Game/\u{3B1}\u{345}"
        let paths = ["Game/\u{3B1}\u{399}", "Game/\u{3B1}\u{399}/x"]

        assertSameAnswer([composed, decomposed], paths)
        assertSameAnswer([decomposed, composed], paths)
    }

    func testRandomTreesGetTheAnswerOfTheRule() {
        var random = SeededGenerator(state: 0x10)
        let names = [
            "Game", "game", "Data", "DATA", "Dat", "Data2", "a", "A", "ß", "SS", "ss", "ẞ", "i", "I",
            "İ", "ı", "é", "É", "e\u{301}", "E\u{301}", "e", "\u{212A}", "k", "ポ", "ホ\u{309A}", "主人公",
            "aＳ", "ǎ", "", "\u{301}", "ﬁ", "fi", "Σ", "ς", "\u{10400}", "\u{10428}",
        ]
        func path() -> String {
            (0..<Int.random(in: 0...4, using: &random))
                .map { _ in names.randomElement(using: &random)! }
                .joined(separator: "/")
        }
        var covered = 0
        for _ in 0..<400 {
            let marks = (0..<Int.random(in: 0...12, using: &random)).map { _ in path() }
            let paths = (0..<40).map { _ in path() } + marks + marks.map { $0 + "/a" }
            assertSameAnswer(marks, paths)
            covered += paths.filter { ruleCovers(marks, $0) }.count
        }
        XCTAssertGreaterThan(covered, 1000)
    }

    func testEveryPairOfASCIICharactersGetsTheAnswerOfTheRule() {
        let characters = (UInt8.min..<0x80).map { "a" + String(UnicodeScalar($0)) }
        for mark in characters { assertSameAnswer([mark], characters) }
    }

    func testTheComparisonsDoNotGrowWithTheMarks() {
        func comparisons(marks: Int, name: (Int) -> String) -> Int {
            var count = 0
            let index = BackupMarkIndex((0..<marks).map(name)) {
                count += 1
                return BackupSetRules.isSameName($0, $1)
            }
            for file in 0..<2000 {
                XCTAssertEqual(index.covers(name(file)), file < marks)
            }
            return count
        }

        XCTAssertEqual(comparisons(marks: 1000) { "Game/Graphics/\($0).png" }, 0)
        // A name outside ASCII meets the marks of its own folder only.
        XCTAssertLessThanOrEqual(comparisons(marks: 1000) { "Game/\($0)/主人公.png" }, 2000)
    }
}
