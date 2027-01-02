// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Mateo M. Additional terms apply: see ADDITIONAL-TERMS.md.

import SwiftUI

// 60-30-10 rule:
//   60% neutral: system backgrounds, primary/secondary text (iOS defaults)
//   30% secondary: tinted surfaces, cards, badges, supporting elements
//   10% accent: CTAs, toggles, active/highlighted states
//
// Accent is brand orange. Secondary is a warm-tinted neutral derived
// from the accent for cohesion.

extension Color {
    /// Brand orange as fixed RGB. `Color.orange` drifts yellow on
    /// inverted sheets, which read inconsistently across contexts.
    static let brand = Color(red: 0.98, green: 0.56, blue: 0.16)

    /// Warm dark amber, or warm off-white peach in light mode.
    static let surface = Color(
        light: (1.00, 0.97, 0.93),
        dark: (0.16, 0.13, 0.10))

    /// The brand hue for the controller ring. The brand color itself has a
    /// contrast of only 2.3 to 1 on a light page.
    static let focusRing = Color(
        light: (0.81, 0.46, 0.13),
        dark: (0.98, 0.56, 0.16))
}

extension Color {
    fileprivate init(light: (CGFloat, CGFloat, CGFloat), dark: (CGFloat, CGFloat, CGFloat)) {
        #if os(iOS)
        self.init(
            uiColor: UIColor { traits in
                let rgb = traits.userInterfaceStyle == .dark ? dark : light
                return UIColor(red: rgb.0, green: rgb.1, blue: rgb.2, alpha: 1.0)
            })
        #else
        self.init(
            nsColor: NSColor(name: nil) { appearance in
                let isDark = appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
                let rgb = isDark ? dark : light
                return NSColor(srgbRed: rgb.0, green: rgb.1, blue: rgb.2, alpha: 1.0)
            })
        #endif
    }
}

extension ShapeStyle where Self == Color {
    static var brand: Color { .brand }
    static var surface: Color { .surface }
    static var destructive: Color { .destructive }
    static var success: Color { .success }
    static var warning: Color { .warning }
}

extension Color {
    static let destructive = Color(
        light: (0.90, 0.24, 0.20),
        dark: (1.00, 0.38, 0.35))

    static let success = Color(
        light: (0.20, 0.72, 0.35),
        dark: (0.35, 0.90, 0.50))

    static let warning = Color(
        light: (0.90, 0.70, 0.10),
        dark: (1.00, 0.82, 0.35))
}

//
// 4-point grid. Pick by role: xxs and xs for hairline gaps and
// inline icons, sm and md for inner padding, lg for grid gutters,
// xl for section padding and screen-edge margins, _2xl and up for
// section breaks.

enum Spacing {
    static let xxs: CGFloat = 2
    static let xs: CGFloat = 4
    static let sm: CGFloat = 6
    static let md: CGFloat = 8
    static let lg: CGFloat = 12
    static let xl: CGFloat = 16
    static let _2xl: CGFloat = 20
    static let _3xl: CGFloat = 32
    static let _4xl: CGFloat = 40
}

// Corner radii, from inline badges up to cards and outer
// containers. `sheet` is the modal sheet panel only.

enum Radius {
    static let xs: CGFloat = 4
    static let sm: CGFloat = 8
    static let md: CGFloat = 12
    static let lg: CGFloat = 16
    static let xl: CGFloat = 24
    static let sheet: CGFloat = 56
}

extension View {
    /// Two-layer shadow for library artwork tiles and hero
    /// cards. The tight first layer defines the edge against the
    /// surface. The diffuse second layer gives ambient elevation.
    /// Apply it after `zoomTransitionSource` in the modifier
    /// chain. The transition source clips its subtree to the
    /// configured snapshot bounds, and that clip would crop a
    /// shadow drawn earlier in the chain.
    func cardShadow() -> some View {
        self
            // Without the compositing group, `.shadow` renders one
            // shadow per drawing primitive in the subtree (artwork,
            // scrim, text, badge - each separately). Flattening
            // first computes the two layers once per card.
            .compositingGroup()
            .shadow(color: .black.opacity(0.05), radius: 1, y: 1)
            .shadow(color: .black.opacity(0.12), radius: 6, y: 2)
    }

    func iconShadow() -> some View {
        shadow(color: .black.opacity(0.5), radius: 3, x: 0, y: 1)
    }

    func elevatedShadow() -> some View {
        shadow(color: .black.opacity(0.25), radius: 8, y: 4)
    }

    /// Drop shadow for hero title text overlaid on game
    /// artwork, both on the splash and inside game-loading
    /// screens.
    func heroTitleShadow() -> some View {
        shadow(radius: 4)
    }

    func textShadow() -> some View {
        shadow(color: .black.opacity(0.7), radius: 3, x: 0, y: 1)
    }

    /// Pin the glass, or the material before iOS 26, to its dark
    /// variant. The player controls (toolbar, D-pad, action buttons,
    /// debug overlay) use it so the tone stays consistent regardless
    /// of the system color scheme or the backdrop brightness.
    func darkGlass() -> some View {
        environment(\.colorScheme, .dark)
    }

    func centeredMessageWidth() -> some View {
        containerRelativeFrame(.horizontal) { width, _ in width * 2 / 3 }
    }

    /// The closed iPhone Duo insets only its sensor strip side, so the
    /// content centers on the screen. It keeps the inset that both sides
    /// share, such as the notch of a turned iPhone. The system draws only
    /// at the strip's top, above the content.
    func centeredOnScreen() -> some View {
        modifier(CenteredOnScreen())
    }
}

private struct CenteredOnScreen: ViewModifier {
    // The reader sits outside the padding. During a rotation, the padding
    // changes the safe area that the padded view itself reads, and a
    // padding that follows that value never settles.
    func body(content: Content) -> some View {
        GeometryReader { screen in
            content
                .padding(.horizontal, min(screen.safeAreaInsets.leading, screen.safeAreaInsets.trailing))
                // The zero minimums keep this frame at the screen size, so a
                // banner that is larger than the screen stays centered.
                .frame(minWidth: 0, maxWidth: .infinity, minHeight: 0, maxHeight: .infinity)
                .ignoresSafeArea(.container, edges: .horizontal)
        }
    }
}

/// Typography tokens for sites that don't fit a SwiftUI semantic
/// text style. Prefer `.body` / `.headline` first. Use these
/// only when the design needs a specific size/weight/design.
enum AppFont {
    /// The Empo wordmark - splash and settings header.
    static let wordmark = Font.system(size: 40, weight: .bold, design: .rounded)

    /// A small bold button label (used by inline CTAs and chips).
    static let buttonSmall = Font.footnote.weight(.semibold)

    /// Monospaced body row used by each line of the debug overlay.
    static let debugBody = Font.system(size: 13, weight: .medium, design: .monospaced)

    /// Bold monospaced title for the game name + RGSS version line
    /// at the top of the debug overlay.
    static let debugTitle = Font.system(size: 14, weight: .bold, design: .monospaced)

    /// Bold monospaced FPS readout (slightly larger than the body
    /// rows so the current frame rate is the first thing the eye
    /// lands on when the overlay is visible).
    static let debugFPS = Font.system(size: 17, weight: .bold, design: .monospaced)
}

//
// Named spring presets.

enum Motion {
    // -- Small elements: buttons, toggles, icons (150-200ms) --

    /// Quick micro-interaction - button press, toggle, small state change.
    static let snappy = Animation.spring(duration: 0.18, bounce: 0.0)

    /// The controller's focus ring on its way from one control to the next.
    static let focusRing = Spring(duration: 0.25, bounce: 0)

    // -- Big elements: cards, rows, navigation, layout shifts (250-350ms) --

    /// General-purpose transition - list changes, layout shifts, navigation.
    static let standard = Animation.spring(duration: 0.3, bounce: 0.0)

    /// Gentle transition - background changes, slow reveals.
    static let gentle = Animation.spring(duration: 0.35, bounce: 0.0)

    /// Slow emphasis - loading reveals, large layout shifts.
    static let slow = Animation.spring(duration: 0.5, bounce: 0.0)

    // -- Specialized presets --

    /// Interactive press response - action buttons, D-pad. Paired with
    /// `PressScale.standard`.
    static let controlPress = Animation.spring(response: 0.2, dampingFraction: 0.7)

    /// Near-instant state change - per-arm highlight on / off in the
    /// D-pad, slider thumb snap, etc.
    static let instant = Animation.easeOut(duration: 0.08)

    /// Soft bouncy - import button arc, tip banner entrance.
    static let bouncy = Animation.spring(duration: 0.25, bounce: 0.15)

    /// Emphasized transition - loading handoffs, reveal beats.
    static let emphasize = Animation.spring(duration: 0.8, bounce: 0)

    /// Ambient float used on splash artwork and similar long-running
    /// decorative loops. Always `.repeatForever(autoreverses: true)`.
    static let float = Animation.easeInOut(duration: 2.4)
        .repeatForever(autoreverses: true)

    /// Spinner rotation - linear and looping.
    static let spinner = Animation.linear(duration: 1)
        .repeatForever(autoreverses: false)

    // -- Stagger --

    /// Interval between successive items in a dense list/grid cascade
    /// (library grid, settings rows). Short so a long list doesn't feel
    /// sluggish by the time the tail catches up.
    static let staggerFast: TimeInterval = 0.04

    /// Slightly wider interval for sparser reveals (D-pad buttons
    /// repopulating after a layout reset). Reads as a deliberate wave
    /// rather than a ripple.
    static let staggerMedium: TimeInterval = 0.06

    /// Initial delay before a cascading controls reveal begins. Gives
    /// the parent layout a beat to settle before buttons start
    /// arriving.
    static let controlsAppearDelay: TimeInterval = 0.15

    // -- Durations (for manual withAnimation(.easeInOut(duration:))) --

    /// Fast - opacity fades, color changes (small elements).
    static let durationFast: TimeInterval = 0.18
    /// Normal - standard transitions (big elements).
    static let durationNormal: TimeInterval = 0.3
    /// Gentle - background changes, slow reveals.
    static let durationGentle: TimeInterval = 0.35
    /// Slow - emphasis transitions, loading reveals.
    static let durationSlow: TimeInterval = 0.5
}

/// Press-scale values used when a button-like surface reacts to
/// touch. Kept as one canonical number so action buttons, cards, and
/// the D-pad press identically.
enum PressScale {
    /// The standard press-down scale.
    static let standard: CGFloat = 0.95
}

enum AppSize {
    static let toolbarButton: CGFloat = 38
    static let listArtwork: CGFloat = 48
    static let infoArtwork: CGFloat = 80
    static let debugOverlayWidth: CGFloat = 220
    /// Fallback height used only until the overlay has reported its
    /// actual rendered size via `DebugOverlayHeightKey`. Long titles or
    /// wrapped lines make the real height grow beyond this.
    static let debugOverlayInitialHeight: CGFloat = 140

    /// Library/settings navigation header tap area.
    static let libraryHeader: CGFloat = 56

    /// Apple HIG minimum interactive target - import button and other
    /// primary CTAs default to this when not otherwise constrained.
    static let minTapTarget: CGFloat = 44

    /// Vertical offset used by the library empty state to lift its
    /// illustration above center when there's a search bar above.
    static let emptyStateOffset: CGFloat = 30

    /// Slider value-label pinned width (right-aligned, so values like
    /// "100%" don't visually jump as the label width fluctuates).
    static let sliderValueLabel: CGFloat = 48
}

/// SF Symbol and small-icon sizing. Use instead of inline
/// `.font(.system(size: N))` on `Image(systemName:)` so icons stay
/// consistent across the app.
enum IconSize {
    /// Inline icon in a settings row, list row, or chip.
    static let row: CGFloat = 24
    /// Placeholder icon inside an empty slot (e.g. missing artwork).
    static let placeholder: CGFloat = 36
    /// Hero icon inside an empty-state illustration.
    static let emptyState: CGFloat = 48
}

/// Layered opacity tokens. Semantics:
///
/// - `Scrim.*` dims what's behind (typically black over the game
///   or a card).
/// - `Alpha.*` is for foreground content opacity (text, icons, rim
///   strokes, hairline dividers).
enum Scrim {
    /// Soft scrim - subtle veil (e.g. bottom-of-hero gradient).
    static let light: Double = 0.3
    /// Medium scrim - typical modal dim.
    static let medium: Double = 0.5
    /// Heavy scrim - full darken (e.g. disclaimer backdrop).
    static let heavy: Double = 0.6
}

enum Alpha {
    /// Muted foreground - secondary text/icons over images.
    static let textMuted: Double = 0.7
    /// High-opacity foreground - primary labels over images.
    static let textHighMuted: Double = 0.9
    /// Subtle rim or hairline divider.
    static let border: Double = 0.2
    /// Brand tint behind `.secondary` surfaces.
    static let brandTintBackground: Double = 0.1
    /// Disabled control foreground (glass CTAs with `.isEnabled == false`).
    static let disabled: Double = 0.4
    /// Drop shadow opacity for small floating affordances.
    static let shadow: Double = 0.2
    /// Filled indicator fills over secondary-styled surfaces.
    static let indicatorFill: Double = 0.3
    /// Hairline stroke over secondary-styled surfaces.
    static let indicatorStroke: Double = 0.4
    /// Dimmed player toolbar opacity - the toolbar rests at this
    /// value while idle and returns to 1 on any touch inside the
    /// player.
    static let toolbarDim: Double = 0.3
}

/// Time-based design tokens. Use for idle timers and other
/// user-perceivable durations that aren't animation curves (those
/// live on `Motion`).
enum Timing {
    /// How long the player toolbar stays at full opacity after the
    /// last touch before dimming back to `Alpha.toolbarDim`.
    static let toolbarIdleDelay: TimeInterval = 3.0
}

/// Default scrim tint baked into `Chip` so small glyph badges get a
/// consistent dim behind them without every site passing a literal.
extension Color {
    static let chipScrim = Color.black.opacity(Scrim.light)
}
