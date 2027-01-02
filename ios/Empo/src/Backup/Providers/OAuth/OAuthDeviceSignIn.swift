// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Mateo M. Additional terms apply: see ADDITIONAL-TERMS.md.

import GameProbe
import Observation
import SwiftUI
import UIKit

/// A sign-in that the user approves on another device, per RFC 8628.
@MainActor
@Observable
final class OAuthDeviceSignIn {

    enum Answer {
        case signedIn(OAuthTokens)
        case cancelled
        /// The user wants the browser sign-in.
        case useThisDevice
    }

    typealias Send = @Sendable (URLRequest) async throws(BackupProviderError) -> HTTPAnswer

    let kind: BackupProviderKind
    /// The code on screen. A new one replaces it when it expires.
    private(set) var code: OAuthDeviceCode?

    @ObservationIgnored private let service: OAuthService
    @ObservationIgnored private let client: OAuthDeviceClient
    @ObservationIgnored private let send: Send
    @ObservationIgnored private var expiry = ContinuousClock.now
    /// The seconds between two questions.
    @ObservationIgnored private var interval = 0.0
    @ObservationIgnored private var polling: Task<Answer, Error>?
    @ObservationIgnored private var closedWith = Answer.cancelled

    init(
        kind: BackupProviderKind, service: OAuthService, client: OAuthDeviceClient,
        send: @escaping Send = { request async throws(BackupProviderError) in
            try await BackupAPISession.shared.send(request, onAnyNetwork: true)
        }
    ) {
        self.kind = kind
        self.service = service
        self.client = client
        self.send = send
    }

    /// Shows the code in a sheet over `screen` until the user answers.
    func run(presenting screen: UIViewController) async throws -> Answer {
        try await getCode()
        // The user can leave the screen while the code loads.
        guard screen.viewIfLoaded?.window != nil, !screen.isBeingDismissed,
            screen.presentedViewController == nil
        else { return .cancelled }
        let host = UIHostingController(rootView: OAuthDeviceSignInHost(signIn: self))
        host.modalPresentationStyle = .overFullScreen
        host.view.backgroundColor = .clear
        screen.present(host, animated: false)
        // Without the sheet, nothing could end the sign-in.
        guard host.presentingViewController != nil else { return .cancelled }

        // The user is on another device, and a controller cannot unlock
        // this one.
        let app = UIApplication.shared
        let wasKeptAwake = app.isIdleTimerDisabled
        app.isIdleTimerDisabled = true
        defer { app.isIdleTimerDisabled = wasKeptAwake }

        let polling = Task { try await waitForAnswer() }
        self.polling = polling
        let result = await polling.result
        // The dismissal below also calls `close(with:)`.
        let wasClosed = polling.isCancelled
        // The caller can show another screen, which needs this one gone.
        if host.presentingViewController != nil {
            await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
                screen.dismiss(animated: true) { continuation.resume() }
            }
        }
        // A request that the user cut off fails as if it were offline.
        return wasClosed ? closedWith : try result.get()
    }

    /// The first answer counts, because the sheet closes after each one.
    func close(with answer: Answer) {
        guard let polling, !polling.isCancelled else { return }
        closedWith = answer
        polling.cancel()
    }

    func getCode() async throws(BackupProviderError) {
        let answer = try await send(
            OAuthForm.request(
                to: client.codeEndpoint,
                fields: ["client_id": client.id, "scope": service.scopes.joined(separator: " ")]))
        guard answer.status == 200 else {
            throw OAuthRefresh.error(
                kind: kind, status: answer.status, body: answer.body,
                retryAfterHeader: answer.retryAfterHeader)
        }
        // A captive portal answers 200 with its own page and no code.
        guard let code = OAuthDeviceCode(body: answer.body) else { throw .offline }
        self.code = code
        interval = code.interval
        expiry = .now + .seconds(code.lifetime)
    }

    /// Asks for the tokens until the user answers. The service sends no
    /// event, and RFC 8628 states the time between two questions.
    func waitForAnswer() async throws -> Answer {
        // The requests in a row that got no answer.
        var failures = 0
        var wait = interval
        while let code {
            try await Task.sleep(for: .seconds(wait))
            do {
                // The code can expire during the wait, which also runs
                // while iOS suspends the app.
                guard ContinuousClock.now < expiry else {
                    try await getCode()
                    (failures, wait) = (0, interval)
                    continue
                }
                let answer = try await askForTokens(code)
                if answer.status == 200 {
                    guard var tokens = OAuthTokens(answer: answer.body) else { continue }
                    tokens.deviceClientId = client.id
                    return .signedIn(tokens)
                }
                switch OAuthDeviceRefusal(
                    kind: kind, status: answer.status, body: answer.body,
                    retryAfterHeader: answer.retryAfterHeader)
                {
                case .pending: break
                // RFC 8628 adds 5 seconds each time.
                case .slowDown: interval += 5
                case .denied: return .cancelled
                case .codeExpired: expiry = .now
                case .failed(let error): throw error
                }
                (failures, wait) = (0, interval)
            } catch let error as BackupProviderError {
                try Task.checkCancellation()
                // The service can come back while the sheet is open. RFC 8628
                // asks for twice the wait each time. The limit keeps the wait
                // short for a user who is online again.
                failures = min(failures + 1, 3)
                wait = interval * Double(1 << failures)
                switch error {
                case .offline, .serverError: break
                case .throttled(let retryAfter): wait = max(wait, retryAfter)
                default: throw error
                }
            }
        }
        return .cancelled
    }

    private func askForTokens(_ code: OAuthDeviceCode) async throws(BackupProviderError) -> HTTPAnswer {
        try await send(
            OAuthForm.request(
                to: service.tokenEndpoint,
                fields: [
                    "client_id": client.id,
                    "client_secret": client.secret,
                    "device_code": code.deviceCode,
                    "grant_type": "urn:ietf:params:oauth:grant-type:device_code",
                ]))
    }
}
