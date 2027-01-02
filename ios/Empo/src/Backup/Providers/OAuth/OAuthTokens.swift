import Foundation
import GameProbe

/// What one OAuth target keeps in the Keychain, per SPEC 8.8.
///
/// The refresh token is the part that matters. Dropbox hands out an
/// access token that expires in about four hours, and a backup runs
/// overnight, so a run that could not refresh would stop every night.
///
/// This value never leaves the Keychain. It never enters
/// `targets.json`, a backup set, a snapshot, or a backup package, per
/// 6.7 and 8.8, and it never rides the sync document of section 10.
struct OAuthTokens: Codable, Equatable, Sendable {

    var accessToken: String
    /// `nil` where the service issued no refresh token. Dropbox
    /// issues one only when the authorization asked for offline
    /// access, so a nil here is a sign-in that has to be redone.
    var refreshToken: String?
    /// When the access token dies, or `nil` where the service stated
    /// no lifetime.
    var expiresAt: Date?
    /// The `OAuthDeviceClient` that got the tokens, or `nil` for the
    /// browser sign-in. Only the same client can refresh them.
    var deviceClientId: String?

    /// How long before the stated death a token counts as dead.
    ///
    /// A token that dies while a 2 GB upload is in flight costs the
    /// whole upload, so the refresh happens early.
    static let earlyRefresh: TimeInterval = 5 * 60

    func isExpired(at now: Date) -> Bool {
        guard let expiresAt else { return false }
        return now.addingTimeInterval(Self.earlyRefresh) >= expiresAt
    }
}

extension OAuthTokens {

    /// The answer of a token endpoint, or `nil` where it holds no token.
    init?(answer body: Data) {
        guard let root = try? JSONSerialization.jsonObject(with: body) as? [String: Any],
            let access = root["access_token"] as? String
        else {
            return nil
        }
        let lifetime = (root["expires_in"] as? NSNumber)?.doubleValue
        self.init(
            accessToken: access,
            refreshToken: root["refresh_token"] as? String,
            expiresAt: lifetime.map { Date().addingTimeInterval($0) })
    }
}
