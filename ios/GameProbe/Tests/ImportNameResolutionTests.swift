// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Mateo M. Additional terms apply: see ADDITIONAL-TERMS.md.

import Foundation
import XCTest

@testable import GameProbe

final class ImportNameResolutionTests: XCTestCase {

    private func context(
        installed: [String] = [],
        inFlight: [String] = [],
        deleting: [String] = [],
        open: [String] = []
    ) -> ImportNameResolution.Context {
        ImportNameResolution.Context(
            installedFolderNames: installed,
            inFlightNames: inFlight,
            deletingNames: deleting,
            openGameNames: open
        )
    }

    func testUniqueTitleIsFreshWithSanitizedName() {
        var batch = Set<String>()
        let outcome = ImportNameResolution.resolve(
            title: "  Pokémon   Z  ", context: context(), reservedBatchKeys: &batch)
        XCTAssertEqual(outcome, .fresh(folderName: "Pokémon Z"))
        XCTAssertTrue(batch.contains("pokémon z"))
    }

    func testInstalledMatchBecomesUpdateWithInstalledCasing() {
        var batch = Set<String>()
        let outcome = ImportNameResolution.resolve(
            title: "TESTING",
            context: context(installed: ["Testing"]),
            reservedBatchKeys: &batch)
        XCTAssertEqual(outcome, .update(installedFolderName: "Testing"))
    }

    func testSanitizedTitleMatchesInstalledName() {
        // The installed copy was imported as "Fate Another" (the
        // sanitizer stripped the slash). A re-import of the raw
        // title must still match it.
        var batch = Set<String>()
        let outcome = ImportNameResolution.resolve(
            title: "Fate/Another",
            context: context(installed: ["Fate Another"]),
            reservedBatchKeys: &batch)
        XCTAssertEqual(outcome, .update(installedFolderName: "Fate Another"))
    }

    func testNameOfAGameThatIsBeingDeletedIsRefused() {
        var batch = Set<String>()
        let outcome = ImportNameResolution.resolve(
            title: "testing",
            context: context(deleting: ["Testing"]),
            reservedBatchKeys: &batch)
        XCTAssertEqual(outcome, .refusedDeleting)
        XCTAssertTrue(batch.isEmpty)
    }

    func testInFlightNameIsRefusedEvenWhenInstalled() {
        var batch = Set<String>()
        let outcome = ImportNameResolution.resolve(
            title: "Testing",
            context: context(installed: ["Testing"], inFlight: ["Testing"]),
            reservedBatchKeys: &batch)
        XCTAssertEqual(outcome, .refusedInFlight)
        XCTAssertTrue(batch.isEmpty)
    }

    func testOpenGameUpdateIsRefusedAndNotReserved() {
        var batch = Set<String>()
        let first = ImportNameResolution.resolve(
            title: "Testing",
            context: context(installed: ["Testing"], open: ["Testing"]),
            reservedBatchKeys: &batch)
        XCTAssertEqual(first, .refusedOpenGame)
        XCTAssertTrue(batch.isEmpty)

        // A retry in the same batch is refused the same way, not
        // silently downgraded to a fresh install.
        let second = ImportNameResolution.resolve(
            title: "Testing",
            context: context(installed: ["Testing"], open: ["Testing"]),
            reservedBatchKeys: &batch)
        XCTAssertEqual(second, .refusedOpenGame)
    }

    func testSecondFreshSelectionWithSameTitleIsRefused() {
        var batch = Set<String>()
        let ctx = context()
        XCTAssertEqual(
            ImportNameResolution.resolve(
                title: "Testing", context: ctx, reservedBatchKeys: &batch),
            .fresh(folderName: "Testing"))
        XCTAssertEqual(
            ImportNameResolution.resolve(
                title: "testing", context: ctx, reservedBatchKeys: &batch),
            .refusedDuplicateInBatch)
    }

    func testSecondSelectionAfterUpdateIsRefused() {
        var batch = Set<String>()
        let ctx = context(installed: ["Testing"])
        XCTAssertEqual(
            ImportNameResolution.resolve(
                title: "Testing", context: ctx, reservedBatchKeys: &batch),
            .update(installedFolderName: "Testing"))
        XCTAssertEqual(
            ImportNameResolution.resolve(
                title: "Testing", context: ctx, reservedBatchKeys: &batch),
            .refusedDuplicateInBatch)
    }

    func testDistinctTitlesDoNotInterfere() {
        var batch = Set<String>()
        let ctx = context(installed: ["Testing"], open: ["Testing"])
        XCTAssertEqual(
            ImportNameResolution.resolve(
                title: "Another Game", context: ctx, reservedBatchKeys: &batch),
            .fresh(folderName: "Another Game"))
    }

    func testOpenGameRefusalIsCaseInsensitive() {
        // The running game's files must never be swapped, even if
        // the open-game name reaches us with different casing than
        // the installed folder listing.
        var batch = Set<String>()
        let outcome = ImportNameResolution.resolve(
            title: "Testing",
            context: context(installed: ["Testing"], open: ["TESTING"]),
            reservedBatchKeys: &batch)
        XCTAssertEqual(outcome, .refusedOpenGame)
    }

    func testOpenGameGuardFiresOnFreshPathToo() {
        // A running game whose container dropped out of the
        // installed list must not have its folder claimed by a
        // fresh install.
        var batch = Set<String>()
        let outcome = ImportNameResolution.resolve(
            title: "Testing",
            context: context(installed: [], open: ["Testing"]),
            reservedBatchKeys: &batch)
        XCTAssertEqual(outcome, .refusedOpenGame)
        XCTAssertTrue(batch.isEmpty)
    }

    func testSanitizedTitleMatchesInFlightName() {
        var batch = Set<String>()
        let outcome = ImportNameResolution.resolve(
            title: "Fate/Another",
            context: context(inFlight: ["Fate Another"]),
            reservedBatchKeys: &batch)
        XCTAssertEqual(outcome, .refusedInFlight)
        XCTAssertTrue(batch.isEmpty)
    }

    func testDuplicateInstalledKeysResolveToTheFirstListing() {
        // Two installed folders that collide case-insensitively:
        // the first listing wins the update target.
        var batch = Set<String>()
        let outcome = ImportNameResolution.resolve(
            title: "testing",
            context: context(installed: ["Testing", "TESTING"]),
            reservedBatchKeys: &batch)
        XCTAssertEqual(outcome, .update(installedFolderName: "Testing"))
    }

    func testTwoDegenerateTitlesCollideInOneBatch() {
        // Both titles sanitize to the fallback name, so they claim
        // the same key.
        var batch = Set<String>()
        let ctx = context()
        XCTAssertEqual(
            ImportNameResolution.resolve(
                title: "...", context: ctx, reservedBatchKeys: &batch),
            .fresh(folderName: "Unknown Game"))
        XCTAssertEqual(
            ImportNameResolution.resolve(
                title: "///", context: ctx, reservedBatchKeys: &batch),
            .refusedDuplicateInBatch)
    }

    func testOpenGameOnlyBlocksItsOwnUpdate() {
        // A DIFFERENT installed game being open must not block this
        // update.
        var batch = Set<String>()
        let outcome = ImportNameResolution.resolve(
            title: "Testing",
            context: context(installed: ["Testing", "Other"], open: ["Other"]),
            reservedBatchKeys: &batch)
        XCTAssertEqual(outcome, .update(installedFolderName: "Testing"))
    }

    func testEveryOpenGameBlocksItsOwnImport() {
        // The Mac app runs several games at once.
        var batch = Set<String>()
        let ctx = context(installed: ["Testing", "Other", "Third"], open: ["Testing", "Other"])
        XCTAssertEqual(
            ImportNameResolution.resolve(title: "Testing", context: ctx, reservedBatchKeys: &batch),
            .refusedOpenGame)
        XCTAssertEqual(
            ImportNameResolution.resolve(title: "other", context: ctx, reservedBatchKeys: &batch),
            .refusedOpenGame)
        XCTAssertEqual(
            ImportNameResolution.resolve(title: "Third", context: ctx, reservedBatchKeys: &batch),
            .update(installedFolderName: "Third"))
    }
}
