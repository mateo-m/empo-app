// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Mateo M. Additional terms apply: see ADDITIONAL-TERMS.md.

import GameProbe
import XCTest

@testable import Empo

@MainActor
final class OAuthDeviceSignInTests: XCTestCase {

    private let endpoint = URL(fileURLWithPath: "/")

    func testTheTokensNameTheClientThatGotThem() async throws {
        let server = FakeServer(answers: [
            (200, code("first")), (428, #"{"error": "authorization_pending"}"#),
            (200, #"{"access_token": "access", "refresh_token": "refresh", "expires_in": 3600}"#),
        ])
        let signIn = signIn(at: server)
        try await signIn.getCode()
        guard case .signedIn(let tokens) = try await signIn.waitForAnswer() else {
            return XCTFail("the sign-in gave no tokens")
        }
        XCTAssertEqual(tokens.accessToken, "access")
        XCTAssertEqual(tokens.refreshToken, "refresh")
        XCTAssertEqual(tokens.deviceClientId, "device")

        let bodies = await server.bodies
        XCTAssertEqual(bodies.first, "client_id=device&scope=files")
        XCTAssertEqual(
            bodies.last,
            "client_id=device&client_secret=secret&device_code=first"
                + "&grant_type=urn%3Aietf%3Aparams%3Aoauth%3Agrant-type%3Adevice_code")
    }

    func testAnExpiredCodeGivesANewOne() async throws {
        let server = FakeServer(answers: [
            (200, code("first")), (400, #"{"error": "expired_token"}"#),
            (200, code("second")), (403, #"{"error": "access_denied"}"#),
        ])
        let signIn = signIn(at: server)
        try await signIn.getCode()
        guard case .cancelled = try await signIn.waitForAnswer() else {
            return XCTFail("a no on the other device did not end the sign-in")
        }
        XCTAssertEqual(signIn.code?.deviceCode, "second")
    }

    func testARequestWithNoAnswerAsksAgain() async throws {
        let server = FakeServer(answers: [(200, code("first")), nil, (200, #"{"access_token": "access"}"#)])
        let signIn = signIn(at: server)
        try await signIn.getCode()
        guard case .signedIn = try await signIn.waitForAnswer() else {
            return XCTFail("the sign-in gave no tokens")
        }
    }

    /// Google refuses a refresh token that another client got.
    func testABuildWithoutTheClientAsksForANewSignIn() async throws {
        let store = OAuthTokenStore(
            targetId: "test",
            service: OAuthTokenStore.Service(
                kind: .googleDrive, tokenEndpoint: endpoint, clientId: "browser"),
            tokens: OAuthTokens(
                accessToken: "old", refreshToken: "refresh", expiresAt: .distantPast,
                deviceClientId: "device"))
        do {
            _ = try await store.accessToken()
            XCTFail("the store gave a dead token")
        } catch {
            XCTAssertEqual(error, .authExpired)
        }
    }

    private func code(_ deviceCode: String) -> String {
        """
        {"device_code": "\(deviceCode)", "user_code": "GQVQ-JKEC", "interval": 0, "expires_in": 60,
         "verification_url": "https://www.google.com/device"}
        """
    }

    private func signIn(at server: FakeServer) -> OAuthDeviceSignIn {
        OAuthDeviceSignIn(
            kind: .googleDrive,
            service: OAuthService(
                authorizationEndpoint: endpoint, tokenEndpoint: endpoint, clientId: "browser",
                redirectURL: endpoint, scopes: ["files"], additionalParameters: [:]),
            client: OAuthDeviceClient(codeEndpoint: endpoint, id: "device", secret: "secret")
        ) { request async throws(BackupProviderError) in try await server.answer(request) }
    }
}

/// Gives its answers in order. A nil one is a request that got none.
private actor FakeServer {
    private var answers: [(status: Int, body: String)?]
    private(set) var bodies: [String] = []

    init(answers: [(status: Int, body: String)?]) { self.answers = answers }

    func answer(_ request: URLRequest) throws(BackupProviderError) -> HTTPAnswer {
        bodies.append(String(bytes: request.httpBody ?? Data(), encoding: .utf8) ?? "")
        guard !answers.isEmpty, let answer = answers.removeFirst() else { throw .offline }
        return HTTPAnswer(status: answer.status, body: Data(answer.body.utf8))
    }
}
