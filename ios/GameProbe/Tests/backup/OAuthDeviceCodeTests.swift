import Foundation
import XCTest

@testable import GameProbe

final class OAuthDeviceCodeTests: XCTestCase {

    /// The sample answer of
    /// https://developers.google.com/identity/protocols/oauth2/limited-input-device
    func testTheAnswerOfGoogleReads() throws {
        let body = Data(
            """
            {"device_code": "4/4-GMMhmHCXhWEzkobqIHGG_EnNYYsAkukHspeYUk9E8", "user_code": "GQVQ-JKEC",
             "verification_url": "https://www.google.com/device", "expires_in": 1800, "interval": 7}
            """.utf8)
        let code = try XCTUnwrap(OAuthDeviceCode(body: body))
        XCTAssertEqual(code.deviceCode, "4/4-GMMhmHCXhWEzkobqIHGG_EnNYYsAkukHspeYUk9E8")
        XCTAssertEqual(code.userCode, "GQVQ-JKEC")
        XCTAssertEqual(code.verificationURL.absoluteString, "https://www.google.com/device")
        XCTAssertEqual(code.lifetime, 1800)
        XCTAssertEqual(code.interval, 7)
    }

    func testAnAnswerWithNoIntervalWaitsFiveSeconds() throws {
        let body = Data(
            """
            {"device_code": "d", "user_code": "u", "verification_uri": "https://example.com", "expires_in": 60}
            """.utf8)
        XCTAssertEqual(try XCTUnwrap(OAuthDeviceCode(body: body)).interval, 5)
    }

    func testAPageInPlaceOfAnAnswerHoldsNoCode() {
        XCTAssertNil(OAuthDeviceCode(body: Data("<html></html>".utf8)))
    }

    func testACodeThatIsAlreadyDeadIsNoCode() {
        let body = Data(
            """
            {"device_code": "d", "user_code": "u", "verification_uri": "https://example.com", "expires_in": 0}
            """.utf8)
        XCTAssertNil(OAuthDeviceCode(body: body))
    }

    private func refusal(_ error: String, status: Int) -> OAuthDeviceRefusal {
        OAuthDeviceRefusal(
            kind: .googleDrive, status: status,
            body: Data(#"{"error": "\#(error)", "error_description": "No"}"#.utf8), retryAfterHeader: nil)
    }

    func testTheCodesOfGoogleDecide() {
        XCTAssertEqual(refusal("authorization_pending", status: 428), .pending)
        XCTAssertEqual(refusal("slow_down", status: 403), .slowDown)
        XCTAssertEqual(refusal("access_denied", status: 403), .denied)
        XCTAssertEqual(refusal("expired_token", status: 400), .codeExpired)
        XCTAssertEqual(refusal("invalid_grant", status: 400), .codeExpired)
    }

    func testAnyOtherAnswerFailsWithItsReason() {
        XCTAssertEqual(refusal("internal_failure", status: 503), .failed(.serverError(status: 503)))
        XCTAssertEqual(
            refusal("invalid_client", status: 401), .failed(.refusal(by: "Google Drive", said: "No")))
    }
}
