// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Mateo M. Additional terms apply: see ADDITIONAL-TERMS.md.

import GameProbe
import SwiftUI
import XCTest

@testable import Empo

@MainActor
final class PermissionCheckSheetTests: ControllerFocusTestCase {
    func testAClosesTheReadySheet() async throws {
        let model = Model()
        try await show(Host(model: model))
        model.isOpen = true
        try await waitUntil {
            let sheet = window.rootViewController?.presentedViewController
            return sheet != nil && sheet?.isBeingPresented == false
        }
        focus.tick()
        focus.handle(.activate)
        try await waitUntil { !model.isOpen }
    }
}

@MainActor @Observable
private final class Model {
    var isOpen = false
}

private struct Host: View {
    @Bindable var model: Model

    var body: some View {
        Button("Open") {}
            .empoSheet(isPresented: $model.isOpen) {
                PermissionCheckSheet(
                    target: TargetDescriptor(
                        id: "test", provider: .googleDrive, label: "Google Drive",
                        accountHint: "someone@example.com", root: ""),
                    result: PermissionCheckResult(
                        steps: [], quota: QuotaReading(usedBytes: 1, limitBytes: 2)))
            }
    }
}
