import Foundation
import GameProbe
import UIKit

/// Which targets of one OAuth service this build can open, per SPEC
/// 8.8.
///
/// Two things have to hold. The build needs the client id of its
/// service, and the target needs its tokens in the Keychain. A target
/// that has a descriptor and no tokens is the placeholder of 8.8: it
/// keeps its row, disabled, until the user signs in.
///
/// Dropbox and Google Drive answer the same way, so the rule lives
/// here once. Each gate states its service and builds its own
/// provider.
@MainActor
protocol OAuthProviderGate: AnyObject {

    associatedtype Target: BackupProvider & AccountReading

    /// The service of section 9 this gate opens.
    static var kind: BackupProviderKind { get }
    /// What a sign-in needs, or `nil` where this build carries no
    /// client id.
    static var service: OAuthService? { get }
    /// What one target's row reads when the build carries no client
    /// id, per 13.5.
    static var noKeyLine: String { get }
    /// What it reads when the target holds no tokens yet.
    static var noTokenLine: String { get }

    /// One store per target, so four transfers in flight share one
    /// refresh instead of making four.
    var stores: [String: OAuthTokenStore] { get set }
    /// One target per id, so its caches, such as the Drive folder id,
    /// live as long as the process.
    var targets: [String: Target] { get set }

    static func makeTarget(tokens: OAuthTokenStore) -> Target
}

/// Why a sign-in saved nothing for a target that holds an account.
enum AccountCheckFailure: Error {
    case otherAccount
    case unreadable
}

extension OAuthProviderGate {

    func cannotOpenLine(for target: TargetDescriptor) -> String? {
        guard target.provider == Self.kind else { return nil }
        if Self.service == nil { return Self.noKeyLine }
        if BackupKeychain.secret(OAuthTokens.self, targetId: target.id) == nil { return Self.noTokenLine }
        return nil
    }

    /// The provider one descriptor opens, or `nil` where it cannot.
    func target(for descriptor: TargetDescriptor) -> Target? {
        guard descriptor.provider == Self.kind, Self.service != nil else { return nil }
        if let existing = targets[descriptor.id] { return existing }
        guard let store = store(for: descriptor.id) else { return nil }
        let target = Self.makeTarget(tokens: store)
        targets[descriptor.id] = target
        return target
    }

    func store(for targetId: String) -> OAuthTokenStore? {
        if let existing = stores[targetId] { return existing }
        guard let service = Self.service else { return nil }
        guard let tokens = BackupKeychain.secret(OAuthTokens.self, targetId: targetId) else { return nil }

        let store = OAuthTokenStore(
            targetId: targetId,
            service: OAuthTokenStore.Service(
                kind: Self.kind, tokenEndpoint: service.tokenEndpoint, clientId: service.clientId,
                deviceClient: service.deviceClient),
            tokens: tokens)
        stores[targetId] = store
        return store
    }

    /// Signs in and writes the tokens for one target.
    ///
    /// It runs at add time and again after the auth loss of 8.10. The
    /// caller runs the permission check of 8.7 after it, because a
    /// re-sign-in reruns the check.
    ///
    /// `accountId` gives the account the target already holds, or `nil`
    /// for a target that holds none yet. It runs after the browser
    /// closes, because the launch can save the id while it is open.
    /// Another account throws before anything is saved, so a run in
    /// progress never writes to it.
    @discardableResult
    func signIn(
        targetId: String, presenting viewController: UIViewController,
        accountId: @MainActor () throws -> String? = { nil }
    ) async throws -> Bool {
        guard let service = Self.service else {
            throw BackupProviderError.rejected(message: Self.noKeyLine)
        }
        guard let tokens = try await tokens(from: service, presenting: viewController) else {
            return false
        }
        try await save(tokens, targetId: targetId, accountId: try accountId(), service: service)
        return true
    }

    /// A controller cannot press anything on the page of a service, so
    /// people who use one sign in on another device where they can.
    private func tokens(
        from service: OAuthService, presenting viewController: UIViewController
    ) async throws -> OAuthTokens? {
        if ControllerFocus.shared.isActive, let client = service.deviceClient {
            let answer = try await OAuthDeviceSignIn(kind: Self.kind, service: service, client: client)
                .run(presenting: viewController)
            switch answer {
            case .signedIn(let tokens): return tokens
            case .cancelled: return nil
            case .useThisDevice: break
            }
        }
        return try await OAuthSignIn.shared.signIn(service: service, presenting: viewController)
    }

    /// Writes the tokens of a sign-in, once they open the account the
    /// target holds.
    func save(
        _ tokens: OAuthTokens, targetId: String, accountId: String?, service: OAuthService
    ) async throws {
        if let accountId {
            guard let signedIn = await account(of: tokens, targetId: targetId, service: service)?.id
            else { throw AccountCheckFailure.unreadable }
            guard signedIn == accountId else { throw AccountCheckFailure.otherAccount }
        }
        // A target with no account id yet may get another account,
        // whose folders the old target's caches do not hold.
        targets[targetId] = nil
        if let store = stores[targetId] {
            try await store.replace(with: tokens)
        } else {
            try BackupKeychain.setSecret(json: tokens, targetId: targetId)
            _ = store(for: targetId)
        }
    }

    private func account(
        of tokens: OAuthTokens, targetId: String, service: OAuthService
    ) async -> BackupAccount? {
        // A store saves the pair it refreshes. With no refresh token
        // this one saves nothing.
        var tokens = tokens
        tokens.refreshToken = nil
        let store = OAuthTokenStore(
            targetId: targetId,
            service: OAuthTokenStore.Service(
                kind: Self.kind, tokenEndpoint: service.tokenEndpoint, clientId: service.clientId,
                deviceClient: service.deviceClient),
            tokens: tokens)
        return await Self.makeTarget(tokens: store).account(onAnyNetwork: true)
    }

    /// Forgets a target's store. Removing a target removes its
    /// secret, per 8.8, and this drops what the process still holds.
    func forget(targetId: String) {
        stores[targetId] = nil
        targets[targetId] = nil
    }
}
