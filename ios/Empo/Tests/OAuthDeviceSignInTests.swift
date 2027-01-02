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

    func testEachRequestWithNoAnswerDoublesTheWait() async throws {
        let server = FakeServer(answers: [
            (200, code("first", interval: 0.1)), nil, (503, "{}"),
            (428, #"{"error": "authorization_pending"}"#),
            (200, #"{"access_token": "access"}"#),
        ])
        let waits = try await waits(at: server)
        XCTAssertGreaterThanOrEqual(waits[1], .milliseconds(200))
        XCTAssertGreaterThanOrEqual(waits[2], .milliseconds(400))
        XCTAssertLessThan(waits[3], waits[2], "an answer did not end the longer wait")
    }

    func testAThrottledRequestWaitsAsLongAsTheServiceSays() async throws {
        let server = FakeServer(
            answers: [(200, code("first")), (429, "{}"), (200, #"{"access_token": "access"}"#)],
            retryAfter: "0.5")
        let waits = try await waits(at: server)
        XCTAssertGreaterThanOrEqual(waits[1], .milliseconds(500))
    }

    func testAThrottledNewCodeWaitsAsLongAsTheServiceSays() async throws {
        let server = FakeServer(
            answers: [
                (200, code("first")), (400, #"{"error": "expired_token"}"#), (429, "{}"),
                (200, code("second")), (200, #"{"access_token": "access"}"#),
            ], retryAfter: "0.5")
        let waits = try await waits(at: server)
        XCTAssertGreaterThanOrEqual(waits[2], .milliseconds(500))
    }

    func testARefusalEndsTheSignInWithItsReason() async throws {
        let server = FakeServer(answers: [(200, code("first")), (401, #"{"error": "invalid_client"}"#)])
        let signIn = signIn(at: server)
        try await signIn.getCode()
        do {
            _ = try await signIn.waitForAnswer()
            XCTFail("the sign-in went on")
        } catch BackupProviderError.rejected {}
    }

    /// The time between each request and the next, up to the tokens.
    private func waits(at server: FakeServer) async throws -> [Duration] {
        let signIn = signIn(at: server)
        try await signIn.getCode()
        guard case .signedIn = try await signIn.waitForAnswer() else {
            XCTFail("the sign-in gave no tokens")
            return []
        }
        let times = await server.times
        return zip(times.dropFirst(), times).map { $0 - $1 }
    }

    func testACodeThatRunsOutDuringTheWaitIsNotSent() async throws {
        let server = FakeServer(answers: [
            (200, code("first", lifetime: 0.001)), nil, (200, code("second")),
            (200, #"{"access_token": "access"}"#),
        ])
        let signIn = signIn(at: server)
        try await signIn.getCode()
        try await Task.sleep(for: .milliseconds(5))
        guard case .signedIn = try await signIn.waitForAnswer() else {
            return XCTFail("the sign-in gave no tokens")
        }
        let sent = await server.bodies.filter { $0.contains("device_code=first") }
        XCTAssertEqual(sent, [])
    }

    func testTheChoiceOfTheUserCountsWhileARequestIsOpen() async throws {
        let server = FakeServer(answers: [(200, code("first"))], hangsAfterwards: true)
        let signIn = signIn(at: server)
        let window = try makeWindow()
        let screen = try XCTUnwrap(window.rootViewController)

        let run = Task { try await signIn.run(presenting: screen) }
        await server.waitForRequests(2)
        XCTAssertTrue(UIApplication.shared.isIdleTimerDisabled)
        signIn.close(with: .useThisDevice)
        signIn.close(with: .cancelled)
        guard case .useThisDevice = try await run.value else {
            return XCTFail("the sign-in lost the choice")
        }
        XCTAssertNil(screen.presentedViewController)
        XCTAssertFalse(UIApplication.shared.isIdleTimerDisabled)
    }

    func testAYesOnTheOtherDeviceCountsOnceTheSheetCloses() async throws {
        let server = FakeServer(answers: [(200, code("first"))])
        let signIn = signIn(at: server)
        let window = try makeWindow()
        let screen = try XCTUnwrap(window.rootViewController)

        let run = Task { try await signIn.run(presenting: screen) }
        let sheetIsOpen = expectation(
            for: NSPredicate { _, _ in
                MainActor.assumeIsolated {
                    screen.presentedViewController?.presentedViewController?.isBeingPresented == false
                }
            }, evaluatedWith: nil)
        await fulfillment(of: [sheetIsOpen], timeout: 10)
        await server.add((200, #"{"access_token": "access"}"#))
        guard case .signedIn = try await run.value else {
            return XCTFail("the sign-in lost the tokens")
        }
        XCTAssertNil(screen.presentedViewController)
    }

    func testARefreshUsesTheClientThatGotTheTokens() async throws {
        let server = FakeServer(answers: [(200, #"{"access_token": "fresh", "expires_in": 3600}"#)])
        let targetId = "test-\(UUID().uuidString)"
        let store = OAuthTokenStore(
            targetId: targetId,
            service: OAuthTokenStore.Service(
                kind: .googleDrive, tokenEndpoint: endpoint, clientId: "browser",
                deviceClient: OAuthDeviceClient(codeEndpoint: endpoint, id: "device", secret: "secret")
            ) { request async throws(BackupProviderError) in try await server.answer(request) },
            tokens: OAuthTokens(
                accessToken: "old", refreshToken: "refresh", expiresAt: .distantPast,
                deviceClientId: "device"))
        addTeardownBlock { try BackupKeychain.removeSecret(targetId: targetId) }
        let token = try await store.accessToken()
        XCTAssertEqual(token, "fresh")
        let bodies = await server.bodies
        XCTAssertEqual(
            bodies, ["client_id=device&client_secret=secret&grant_type=refresh_token&refresh_token=refresh"])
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

    private func makeWindow() throws -> UIWindow {
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.first as? UIWindowScene)
        let window = UIWindow(windowScene: scene)
        window.rootViewController = UIViewController()
        window.isHidden = false
        return window
    }

    private func code(_ deviceCode: String, lifetime: Double = 60, interval: Double = 0) -> String {
        """
        {"device_code": "\(deviceCode)", "user_code": "GQVQ-JKEC", "interval": \(interval), "expires_in": \(lifetime),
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
    private let hangsAfterwards: Bool
    private let retryAfter: String?
    private var waiter: (count: Int, continuation: CheckedContinuation<Void, Never>)?
    private(set) var bodies: [String] = []
    private(set) var times: [ContinuousClock.Instant] = []

    init(
        answers: [(status: Int, body: String)?], hangsAfterwards: Bool = false, retryAfter: String? = nil
    ) {
        self.answers = answers
        self.hangsAfterwards = hangsAfterwards
        self.retryAfter = retryAfter
    }

    func add(_ answer: (status: Int, body: String)) {
        answers.append(answer)
    }

    func waitForRequests(_ count: Int) async {
        guard bodies.count < count else { return }
        await withCheckedContinuation { waiter = (count, $0) }
    }

    func answer(_ request: URLRequest) async throws(BackupProviderError) -> HTTPAnswer {
        times.append(.now)
        bodies.append(String(bytes: request.httpBody ?? Data(), encoding: .utf8) ?? "")
        if let waiter, bodies.count >= waiter.count {
            waiter.continuation.resume()
            self.waiter = nil
        }
        if answers.isEmpty, hangsAfterwards { try? await Task.sleep(for: .seconds(60)) }
        guard !answers.isEmpty, let answer = answers.removeFirst() else { throw .offline }
        return HTTPAnswer(
            status: answer.status, body: Data(answer.body.utf8),
            headers: retryAfter.map { ["Retry-After": $0] } ?? [:])
    }
}
