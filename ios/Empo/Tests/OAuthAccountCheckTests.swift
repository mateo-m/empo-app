// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Mateo M. Additional terms apply: see ADDITIONAL-TERMS.md.

import GameProbe
import XCTest

@testable import Empo

/// A second sign-in to a target has to open the account it holds.
@MainActor
final class OAuthAccountCheckTests: XCTestCase {

    private let targetId = "test-\(UUID().uuidString)"
    private let old = OAuthTokens(accessToken: "old", refreshToken: "old-refresh", expiresAt: nil)

    override func tearDown() async throws {
        try BackupKeychain.removeSecret(targetId: targetId)
    }

    func testAnotherAccountWithTheSameEmailSavesNothing() async throws {
        try BackupKeychain.setSecret(json: old, targetId: targetId)
        do {
            try await signIn(token: "dbid:2", accountId: "dbid:1")
            XCTFail("the other account was saved")
        } catch {
            XCTAssertTrue(error is WrongAccount, "\(error)")
        }
        XCTAssertEqual(savedTokens, old)
    }

    func testAnAccountThatDoesNotReadSavesNothing() async throws {
        try BackupKeychain.setSecret(json: old, targetId: targetId)
        do {
            try await signIn(token: "", accountId: "dbid:1")
            XCTFail("an unknown account was saved")
        } catch {
            XCTAssertEqual(error as? BackupProviderError, .offline)
        }
        XCTAssertEqual(savedTokens, old)
    }

    func testTheSameAccountReplacesTheTokens() async throws {
        try BackupKeychain.setSecret(json: old, targetId: targetId)
        try await signIn(token: "dbid:1", accountId: "dbid:1")
        XCTAssertEqual(savedTokens?.accessToken, "dbid:1")
        XCTAssertEqual(savedTokens?.refreshToken, "new-refresh")
    }

    func testATargetWithNoAccountYetTakesAnyAccount() async throws {
        try await signIn(token: "dbid:2", accountId: nil)
        XCTAssertEqual(savedTokens?.accessToken, "dbid:2")
    }

    private var savedTokens: OAuthTokens? {
        BackupKeychain.secret(OAuthTokens.self, targetId: targetId)
    }

    private func signIn(token: String, accountId: String?) async throws {
        try await FakeGate().save(
            OAuthTokens(accessToken: token, refreshToken: "new-refresh", expiresAt: nil),
            targetId: targetId, accountId: accountId, service: try XCTUnwrap(FakeGate.service))
    }
}

@MainActor
private final class FakeGate: OAuthProviderGate {
    static let kind = BackupProviderKind.dropbox
    static let service: OAuthService? = URL(string: "https://example.com").map {
        OAuthService(
            authorizationEndpoint: $0, tokenEndpoint: $0, clientId: "client", redirectURL: $0,
            scopes: [], additionalParameters: [:])
    }
    static let noKeyLine = ""
    static let noTokenLine = ""

    var stores: [String: OAuthTokenStore] = [:]
    var targets: [String: FakeTarget] = [:]

    static func makeTarget(tokens: OAuthTokenStore) -> FakeTarget { FakeTarget(tokens: tokens) }
}

/// Each access token is the id of its account, and every account has
/// the same email.
private struct FakeTarget: BackupProvider, AccountReading {
    let tokens: OAuthTokenStore
    let capabilities = TargetCapabilities()

    func account() async -> BackupAccount? {
        guard let id = try? await tokens.accessToken(), !id.isEmpty else { return nil }
        return BackupAccount(id: id, name: "Player One", email: "player@example.com", photo: nil)
    }

    func list(prefix: String) async throws(BackupProviderError) -> [RemoteObject] { [] }
    func put(localFile: URL, path: String) async throws(BackupProviderError) {}
    func confirm(path: String) async throws(BackupProviderError) -> PutConfirmation { throw .offline }
    func get(path: String, localFile: URL) async throws(BackupProviderError) {}
    func delete(paths: [String]) async throws(BackupProviderError) {}
    func quota() async throws(BackupProviderError) -> QuotaReading? { nil }
}
