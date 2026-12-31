// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Mateo M. Additional terms apply: see ADDITIONAL-TERMS.md.

import Foundation
import UIKit

/// Tracks unclean engine terminations via per-game marker files.
///
/// While a session runs, the marker `<container>/EmpoState/.session-active`
/// is present. A clean exit removes it. If it is still present on
/// the next launch, the previous session died unexpectedly (user
/// force-kill, OOM, C++ crash). Exception: when an update replaced
/// the binary in the meantime (redeploy, TestFlight, App Store),
/// the marker belongs to a prior install, and we discard it.
///
/// Per-game placement (vs. a single top-level marker) means we
/// also know WHICH game crashed. That gives context for the
/// recovery alert, and it lets us clean up only the affected
/// container's transient state.
@MainActor
final class CrashTracker {

    /// True iff launch found a marker from THIS install.
    /// Becomes false once `consumeRecovery()` has run, so repeated
    /// checks after we handle the alert do not re-trigger.
    private(set) var pendingCrashRecovery: Bool

    /// The session that was open when Empo went to the background and
    /// did not come back: iOS or the player ended Empo there.
    private var backgroundEnd: BackgroundSession?

    /// The detail in the marker that launch found.
    private var lastSession: GameCrashDetail?

    /// The detail that each marker write puts in the marker. Empo runs
    /// one game at a time.
    private(set) var session: GameCrashDetail?
    private var sessionContainer: GameContainer?

    init() {
        pendingCrashRecovery = false
        let center = NotificationCenter.default
        center.addObserver(
            forName: UIApplication.didReceiveMemoryWarningNotification, object: nil, queue: .main
        ) {
            [weak self] _ in
            MainActor.assumeIsolated {
                self?.session?.memoryWarning = true
                self?.rewriteMarker()
            }
        }
        for (name, isActive) in [
            (UIApplication.willResignActiveNotification, false),
            (UIApplication.didBecomeActiveNotification, true),
        ] {
            center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated {
                    if !isActive {
                        UserDefaults.standard.set(Date(), forKey: DefaultsKey.lastResignActive)
                    }
                    self?.session?.appActive = isActive
                    self?.rewriteMarker()
                }
            }
        }
        center.addObserver(forName: ProcessInfo.thermalStateDidChangeNotification, object: nil, queue: .main)
        {
            [weak self] _ in
            MainActor.assumeIsolated { self?.rewriteMarker() }
        }
        for container in GameContainer.discover() {
            let backgroundURL = container.backgroundSessionMarkerURL
            // An update also ends Empo in the background.
            if let session = Self.readBackgroundMarker(at: backgroundURL),
                Self.isMarkerFromCurrentInstall(at: backgroundURL)
            {
                backgroundEnd = session
            } else {
                try? FileManager.default.removeItem(at: backgroundURL)
            }

            let url = container.sessionActiveMarkerURL
            guard FileManager.default.fileExists(atPath: url.path) else { continue }
            if Self.isMarkerFromCurrentInstall(at: url) {
                pendingCrashRecovery = true
                if let detail = FileManager.default.contents(atPath: url.path).flatMap({
                    try? JSONDecoder().decode(GameCrashDetail.self, from: $0)
                }) {
                    lastSession = detail
                }
                // Do not break. Keep the scan, so we also notice
                // any other stale markers from the current install.
                // This is rare: it only occurs when multiple games
                // are somehow active at once, which the rest of the
                // app structurally prevents.
            } else {
                // A stale marker from a previous install. The
                // session it recorded cannot have run in this
                // binary, so treat it as resolved and clean up.
                // This avoids a spurious "did not exit cleanly"
                // alert on the first launch after a redeploy.
                try? FileManager.default.removeItem(at: url)
            }
        }
    }

    /// Marks the pending recovery as handled. Call it once the UI
    /// has shown the alert, so subsequent reads see false.
    ///
    /// It also deletes every current-install marker on disk, so the
    /// next launch does not trigger the same alert again. Without
    /// this step, a force-quit after the alert would show the alert
    /// again on every later launch. The marker outlives the
    /// in-memory flag because no clean game exit ran to remove it.
    /// Returns the detail of the session that the marker recorded.
    func consumeRecovery() -> GameCrashDetail? {
        pendingCrashRecovery = false
        defer { lastSession = nil }
        let fm = FileManager.default
        for container in GameContainer.discover() {
            let url = container.sessionActiveMarkerURL
            guard fm.fileExists(atPath: url.path) else { continue }
            if Self.isMarkerFromCurrentInstall(at: url) {
                try? fm.removeItem(at: url)
            }
        }
        return lastSession
    }

    func beginSession(_ detail: GameCrashDetail, in container: GameContainer) {
        session = detail
        sessionContainer = container
        writeMarker(for: container)
    }

    /// Each write reads the memory and the heat again, so that the
    /// marker has the values from before the end of Empo.
    func writeMarker(for container: GameContainer) {
        session?.resources = .read()
        container.ensureEmpoStateDirectory()
        FileManager.default.createFile(
            atPath: container.sessionActiveMarkerURL.path,
            contents: session.flatMap { try? JSONEncoder().encode($0) }
        )
    }

    func removeMarker(for container: GameContainer) {
        try? FileManager.default.removeItem(at: container.sessionActiveMarkerURL)
    }

    /// A warning that comes while no marker is on disk goes in the next
    /// write. The marker is not written again after something removed it,
    /// so that it cannot bring back the folder of a deleted game.
    private func rewriteMarker() {
        guard let sessionContainer,
            FileManager.default.fileExists(atPath: sessionContainer.sessionActiveMarkerURL.path)
        else { return }
        writeMarker(for: sessionContainer)
    }

    /// Returns the session once, and deletes the markers, so that no
    /// later call or launch reports it again.
    func consumeBackgroundEnd() -> BackgroundSession? {
        guard let backgroundEnd else { return nil }
        self.backgroundEnd = nil
        for container in GameContainer.discover() {
            removeBackgroundMarker(for: container)
        }
        return backgroundEnd
    }

    func writeBackgroundMarker(_ session: BackgroundSession, for container: GameContainer) {
        container.ensureEmpoStateDirectory()
        FileManager.default.createFile(
            atPath: container.backgroundSessionMarkerURL.path,
            contents: try? JSONEncoder().encode(session)
        )
    }

    func removeBackgroundMarker(for container: GameContainer) {
        try? FileManager.default.removeItem(at: container.backgroundSessionMarkerURL)
    }

    /// Returns the marker of a game that is in the background, and deletes it.
    func takeBackgroundMarker(for container: GameContainer) -> BackgroundSession? {
        let url = container.backgroundSessionMarkerURL
        defer { try? FileManager.default.removeItem(at: url) }
        return Self.readBackgroundMarker(at: url)
    }

    private static func readBackgroundMarker(at url: URL) -> BackgroundSession? {
        FileManager.default.contents(atPath: url.path).flatMap {
            try? JSONDecoder().decode(BackgroundSession.self, from: $0)
        }
    }

    /// Compare the marker's mtime with the executable's bundle
    /// mtime. Every install replaces the bundle executable, so its
    /// mtime is a reliable install-time proxy across simulators,
    /// real devices, TestFlight, and App Store updates.
    private static func isMarkerFromCurrentInstall(at markerURL: URL) -> Bool {
        let fm = FileManager.default
        guard let markerAttrs = try? fm.attributesOfItem(atPath: markerURL.path),
            let markerMtime = markerAttrs[.modificationDate] as? Date
        else {
            // We could not stat the marker. Assume the current
            // install, so we do not silently swallow a real crash.
            // Conservative default.
            return true
        }

        guard let execPath = Bundle.main.executablePath,
            let bundleAttrs = try? fm.attributesOfItem(atPath: execPath),
            let bundleMtime = bundleAttrs[.modificationDate] as? Date
        else {
            return true
        }

        return markerMtime > bundleMtime
    }
}
