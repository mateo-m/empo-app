// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Mateo M. Additional terms apply: see ADDITIONAL-TERMS.md.

import AppKit
import Observation
import SwiftUI

@MainActor @Observable
final class MacUpdates {
    static let shared = MacUpdates()

    private(set) var status: UpdateChecker.Status = .unknown
    private var launchCheck: Task<Void, Never>?
    private var isCheckingNow = false

    func checkIfStale() {
        guard UpdateChecker.isSideloadBuild else { return }
        launchCheck = Task {
            status = .checking
            status = await UpdateChecker.checkIfStale()
        }
    }

    /// Shows the result in a dialog, also when there is no update.
    func checkNow() async {
        guard !isCheckingNow else { return }
        isCheckingNow = true
        await launchCheck?.value
        status = .checking
        status = await UpdateChecker.checkNow()
        // A modal loop inside a task blocks the main queue until the answer.
        RunLoop.main.perform { MainActor.assumeIsolated { self.showResult() } }
    }

    private func showResult() {
        defer { isCheckingNow = false }
        switch status {
        case .available(let latestVersion, let releaseURL):
            EmpoDialog("Update available: v\(latestVersion)", emblem: "arrow.down.circle") {
                Button("Not now", role: .cancel) {}
                Button("Update") { NSWorkspace.shared.open(releaseURL) }
            }.runModal()
        case .upToDate:
            EmpoDialog(
                "Up to date", emblem: "checkmark.circle",
                message: Text("You have the newest version of Empo.")
            ) {
                Button("Got it") {}
            }.runModal()
        case .failed(let message):
            EmpoDialog(
                "Couldn't check for updates", emblem: "exclamationmark.triangle", message: Text(message)
            ) {
                Button("Got it") {}
            }.runModal()
        case .unknown, .checking:
            break
        }
    }
}
