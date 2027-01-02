// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Mateo M. Additional terms apply: see ADDITIONAL-TERMS.md.

import AppKit

// The shared sheets name their colors after UIKit's grouped backgrounds.
// On the Mac, those names are the window and the card of a grouped form.
extension NSColor {
    static let systemGroupedBackground = NSColor.windowBackgroundColor
    static let secondarySystemGroupedBackground = NSColor.quaternarySystemFill
}
