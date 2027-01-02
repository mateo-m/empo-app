// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Mateo M. Additional terms apply: see ADDITIONAL-TERMS.md.

import XCTest

@testable import Empo

final class BackupTransferSessionTests: XCTestCase {

    private static let session = BackupTransferSession(
        identifier: "sh.mateo.empo.backup.transfers.tests",
        silenceBeforeAskingTheServer: .milliseconds(500))
    /// Nothing listens on the discard port of the Simulator's Mac.
    private let request = URLRequest(url: URL(string: "https://localhost:9/folder/file")!)
    private var file: URL!

    override func setUpWithError() throws {
        try super.setUpWithError()
        file = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try Data("save".utf8).write(to: file)
    }

    override func tearDown() {
        try? FileManager.default.removeItem(at: file)
        super.tearDown()
    }

    func testAnUploadToAServerThatIsDownStopsAsOffline() async {
        var request = request
        request.httpMethod = "PUT"
        do {
            _ = try await Self.session.upload(file: file, request: request, path: "file")
            XCTFail("the upload got an answer")
        } catch {
            XCTAssertEqual(error, .offline)
        }
    }

    func testADownloadFromAServerThatIsDownStopsAsOffline() async {
        do {
            _ = try await Self.session.download(request, to: file, path: "file")
            XCTFail("the download got an answer")
        } catch {
            XCTAssertEqual(error, .offline)
        }
    }
}
