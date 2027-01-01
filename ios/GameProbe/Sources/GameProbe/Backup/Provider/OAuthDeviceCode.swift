import Foundation

/// The codes of a sign-in that the user approves on another device, per
/// RFC 8628. The user opens `verificationURL` there and enters
/// `userCode`, while Empo asks the service for the answer.
public struct OAuthDeviceCode: Equatable, Sendable {

    public let deviceCode: String
    public let userCode: String
    public let verificationURL: URL
    /// In seconds.
    public let lifetime: Double
    /// The seconds between two questions.
    public let interval: Double

    public init?(body: Data) {
        guard let root = (try? JSONSerialization.jsonObject(with: body)) as? [String: Any],
            let deviceCode = root["device_code"] as? String,
            let userCode = root["user_code"] as? String,
            // Google sends `verification_url`. RFC 8628 names it
            // `verification_uri`.
            let address = (root["verification_url"] ?? root["verification_uri"]) as? String,
            let verificationURL = URL(string: address),
            let lifetime = (root["expires_in"] as? NSNumber)?.doubleValue, lifetime > 0
        else { return nil }
        self.deviceCode = deviceCode
        self.userCode = userCode
        self.verificationURL = verificationURL
        self.lifetime = lifetime
        interval = (root["interval"] as? NSNumber)?.doubleValue ?? 5
    }
}

/// Why a question for the tokens got none.
public enum OAuthDeviceRefusal: Equatable, Sendable {
    /// The user has not answered yet.
    case pending
    /// The service wants more time between two questions.
    case slowDown
    /// The user said no on the other device.
    case denied
    case codeExpired
    case failed(BackupProviderError)

    /// Google sends these codes with 403 and 428, and RFC 8628 with 400,
    /// so the status decides nothing.
    public init(kind: BackupProviderKind, status: Int, body: Data, retryAfterHeader: String?) {
        let root = (try? JSONSerialization.jsonObject(with: body)) as? [String: Any]
        switch root?["error"] as? String {
        case "authorization_pending": self = .pending
        case "slow_down": self = .slowDown
        case "access_denied": self = .denied
        // RFC 6749 uses `invalid_grant` for any grant that expired.
        case "expired_token", "invalid_grant": self = .codeExpired
        default:
            let error = OAuthRefresh.error(
                kind: kind, status: status, body: body, retryAfterHeader: retryAfterHeader)
            switch error {
            // An outage ends before the code does.
            case .throttled, .serverError: self = .slowDown
            default: self = .failed(error)
            }
        }
    }
}
