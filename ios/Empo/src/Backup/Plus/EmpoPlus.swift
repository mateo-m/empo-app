import AuthenticationServices
import Foundation
import GameProbe
import Observation
import SwiftUI

@MainActor
@Observable
final class EmpoPlus {

    static let shared = EmpoPlus()

    enum SignInFailure: Error {
        case cancelled
        case server
        /// The account is signed in on the most devices it can have.
        case tooManyDevices
        case notSaved
    }

    static let joinURL = URL(string: "https://www.patreon.com/checkout/empo_app?rid=29989848")!
    private static let api = URL(string: "https://api.empo.mateo.sh")!
    private static let callbackScheme = "empo"
    private static let publicKey = Data([
        0xfd, 0x8e, 0x33, 0xf6, 0xb8, 0x61, 0x36, 0x34, 0x6c, 0x3d, 0xd5, 0xc1, 0x12, 0x78, 0x6e, 0x70,
        0x66, 0xc3, 0x40, 0x30, 0x2e, 0xc8, 0xc5, 0x2e, 0xa6, 0x0a, 0x9a, 0x3c, 0x0f, 0xaa, 0x4e, 0xb0,
    ])

    private(set) var pass: PlusPass?
    private var renewal: String?
    private var renewing: Task<Bool, Never>?
    /// The Keychain can refuse a read, for example on a launch before
    /// the first unlock. `renew` reads it again.
    private var keychainWasRead = false

    private init() {
        readTheKeychain()
    }

    private func readTheKeychain() {
        do {
            let stored = try BackupKeychain.plus()
            renewal = stored.renewal
            pass = stored.pass.flatMap { PlusPass($0, publicKey: Self.publicKey) }
            keychainWasRead = true
        } catch {
            BackupLog.line("EmpoPlus", "The Plus sign-in was not read: \(error)")
        }
    }

    var isSignedIn: Bool { renewal != nil }

    var hasPlus: Bool { (pass?.grantsPlus(at: .now) ?? false) || PlusStore.shared.isSubscribed }

    /// `hasPlus` is current when this returns.
    func refresh() async {
        async let renewed = renew()
        await PlusStore.shared.refresh()
        _ = await renewed
    }

    /// With `replace`, the server signs out the other devices of the
    /// account when it is at its device limit.
    func signIn(using session: WebAuthenticationSession, replace: Bool = false) async throws(SignInFailure) {
        let state = UUID().uuidString
        guard let device = try? PlusDeviceKey.publicKey() else { throw .server }
        let start = Self.api.appending(path: "patreon/start").appending(queryItems: [
            URLQueryItem(name: "state", value: state),
            URLQueryItem(name: "device", value: device),
            URLQueryItem(name: "replace", value: replace ? "true" : "false"),
        ])

        let callback: URL
        ControllerFocus.shared.webSignIns += 1
        do {
            defer { ControllerFocus.shared.webSignIns -= 1 }
            callback = try await session.authenticate(
                using: start, callbackURLScheme: Self.callbackScheme)
        } catch ASWebAuthenticationSessionError.canceledLogin {
            throw .cancelled
        } catch {
            throw .server
        }

        let items = URLComponents(url: callback, resolvingAgainstBaseURL: false)?.queryItems ?? []
        let value = { (name: String) in items.first { $0.name == name }?.value }
        guard value("state") == state else { throw .server }
        if let error = value("error") {
            // Patreon sends `access_denied` when the user presses Deny.
            switch error {
            case "server": throw .server
            case "too_many_devices": throw .tooManyDevices
            default: throw .cancelled
            }
        }
        // A server from before the sign-in code puts the pass in the link.
        if let pass = value("pass"), let renewal = value("renewal") {
            try keep(pass: pass, renewal: renewal)
            return
        }
        guard let code = value("code") else { throw .server }
        try await finish(code: code)
    }

    private struct Finish: Encodable {
        let code: String
        let signature: String
    }

    private func finish(code: String) async throws(SignInFailure) {
        guard let signature = try? PlusDeviceKey.sign("finish \(code)") else { throw .server }
        let request = Self.post("finish", Finish(code: code, signature: signature))
        guard let (data, response) = try? await URLSession.shared.data(for: request),
            let status = (response as? HTTPURLResponse)?.statusCode
        else { throw .server }
        if status == 409 { throw .tooManyDevices }
        guard status == 200,
            let issued = try? JSONDecoder().decode([String: String].self, from: data),
            let pass = issued["pass"], let renewal = issued["renewal"]
        else { throw .server }
        try keep(pass: pass, renewal: renewal)
    }

    /// Returns false when the API did not answer.
    @discardableResult
    func renew(force: Bool = false) async -> Bool {
        if let renewing { return await renewing.value }
        if !keychainWasRead { readTheKeychain() }
        guard let renewal, force || pass?.needsRenewal(at: .now) ?? true else { return true }
        let task = Task { await self.renew(with: renewal) }
        renewing = task
        defer { renewing = nil }
        return await task.value
    }

    func signOut() {
        if let renewal {
            // The server deletes its copy of the Patreon sign-in. When
            // the call fails, the server deletes it after 90 days.
            if let request = Self.signed("sign-out", renewal: renewal) {
                Task { _ = try? await URLSession.shared.data(for: request) }
            }
        }
        do {
            try BackupKeychain.removePlus()
        } catch {
            BackupLog.line("EmpoPlus", "The Plus sign-in was not removed: \(error)")
        }
        pass = nil
        renewal = nil
    }

    private struct Signed: Encodable {
        let renewal: String
        let time: Int64
        let signature: String
    }

    /// The server takes a call only when its time is later than the time
    /// of the last call, so a copied call can't run again.
    private static func signed(_ action: String, renewal: String) -> URLRequest? {
        let time = Int64(Date.now.timeIntervalSince1970 * 1000)
        guard let signature = try? PlusDeviceKey.sign("\(action) \(time)") else { return nil }
        return post(action, Signed(renewal: renewal, time: time, signature: signature))
    }

    private static func post(_ action: String, _ body: some Encodable) -> URLRequest {
        var request = URLRequest(url: api.appending(path: "patreon/\(action)"))
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "content-type")
        request.httpBody = try? JSONEncoder().encode(body)
        return request
    }

    private func renew(with renewal: String) async -> Bool {
        guard let request = Self.signed("renew", renewal: renewal),
            let (data, response) = try? await URLSession.shared.data(for: request),
            let status = (response as? HTTPURLResponse)?.statusCode,
            // A sign-out or a new sign-in during the call wins.
            renewal == self.renewal
        else { return false }
        if status == 401 {
            // Patreon refused the sign-in. The pass stays good until it
            // ends, and the Plus screen asks for a new sign-in.
            do {
                try BackupKeychain.removePlusRenewal()
            } catch {
                BackupLog.line("EmpoPlus", "The refused renewal stays in the Keychain: \(error)")
            }
            self.renewal = nil
            return true
        }
        guard status == 200,
            let issued = try? JSONDecoder().decode([String: String].self, from: data),
            let pass = issued["pass"]
        else { return false }
        return (try? keep(pass: pass, renewal: renewal)) != nil
    }

    private func keep(pass text: String, renewal: String) throws(SignInFailure) {
        guard let pass = PlusPass(text, publicKey: Self.publicKey) else { throw .server }
        do {
            try BackupKeychain.setPlus(pass: text, renewal: renewal)
        } catch {
            // A sign-in kept only in memory is gone at the next launch.
            BackupLog.line("EmpoPlus", "The Plus sign-in was not saved: \(error)")
            throw .notSaved
        }
        self.pass = pass
        self.renewal = renewal
    }
}
