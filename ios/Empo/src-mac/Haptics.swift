// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Mateo M. Additional terms apply: see ADDITIONAL-TERMS.md.

/// A Mac has no haptics for a button press. This lets the shared buttons
/// and dialogs build for it.
enum Haptics {
    static func tap() {}
    static func impact() {}
}
