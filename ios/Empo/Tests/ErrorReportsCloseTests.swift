// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Mateo M. Additional terms apply: see ADDITIONAL-TERMS.md.

import Network
import XCTest

@testable import Empo

final class ErrorReportsCloseTests: XCTestCase {

    /// The Send error reports switch calls this on the main thread.
    @MainActor
    func testTurningReportsOffDoesNotWaitForAServerThatNeverAnswers() async throws {
        let listener = try NWListener(using: .tcp, on: .any)
        defer { listener.cancel() }
        let ready = expectation(description: "the server listens")
        listener.stateUpdateHandler = { if $0 == .ready { ready.fulfill() } }
        let connected = expectation(description: "the report is on its way")
        connected.assertForOverFulfill = false
        // An open connection that gets no answer.
        nonisolated(unsafe) var connections: [NWConnection] = []
        listener.newConnectionHandler = { connection in
            connections.append(connection)
            connection.start(queue: .global())
            connected.fulfill()
        }
        listener.start(queue: DispatchQueue(label: "server"))
        await fulfillment(of: [ready], timeout: 10)
        let port = try XCTUnwrap(listener.port).rawValue

        // A local build with a DSN starts the reports with the app.
        ErrorReports.apply(enabled: false)
        ErrorReports.apply(enabled: true, dsn: "http://key@127.0.0.1:\(port)/1")
        ErrorReports.coreDidNotOpen("Test.framework", reason: "test")
        await fulfillment(of: [connected], timeout: 10)

        let time = ContinuousClock().measure { ErrorReports.apply(enabled: false) }
        XCTAssertLessThan(time, .seconds(1))
    }
}
