// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Mateo M. Additional terms apply: see ADDITIONAL-TERMS.md.

import GameProbe
import SwiftUI

struct GameCard: View {
    let game: GameEntry
    var isPaused: Bool = false
    var onStopImport: (() -> Void)?
    /// Hero-zoom anchor for the ready-state grid card. The source
    /// must wrap only the artwork square: its config paints a black
    /// backdrop, and around the whole card that backdrop bleeds
    /// through the transparent title zone of the `.under` layout.
    var heroTransitionID: String?
    var heroNamespace: Namespace.ID?
    @Environment(\.appSettings) private var settings
    @State private var titleHeight: CGFloat = 40

    private var titlePosition: TitlePosition { settings.titlePosition }

    var body: some View {
        switch titlePosition {
        case .inside: heroSource(insideCard)
        case .under: underCard
        }
    }

    @ViewBuilder
    private func heroSource<V: View>(_ view: V) -> some View {
        if let heroTransitionID, let heroNamespace {
            view.zoomTransitionSource(id: heroTransitionID, in: heroNamespace, cornerRadius: Radius.md)
        } else {
            view
        }
    }

    private var insideCard: some View {
        Color.clear
            .aspectRatio(1, contentMode: .fit)
            .overlay { artworkView }
            .overlay(alignment: .bottom) {
                Rectangle()
                    .fill(.ultraThinMaterial)
                    .mask(
                        LinearGradient(
                            stops: [
                                .init(color: .white, location: 0),
                                .init(color: .white.opacity(0.6), location: 0.5),
                                .init(color: .clear, location: 1.0),
                            ],
                            startPoint: .bottom,
                            endPoint: .top
                        )
                    )
                    .frame(height: titleHeight * 2.5)
                    .allowsHitTesting(false)
                    // Force dark scheme on the material so its tint
                    // stays dark. This keeps the white title readable
                    // against every artwork. Scoped here so
                    // the artwork placeholder underneath keeps its
                    // actual-scheme color.
                    .darkGlass()
            }
            .overlay(alignment: .bottomLeading) {
                VStack(alignment: .leading, spacing: 1) {
                    Text(game.title)
                        .font(.caption)
                        .fontWeight(.semibold)
                        .foregroundStyle(.white)
                        .textShadow()
                        .lineLimit(2)
                        .minimumScaleFactor(0.75)
                        .multilineTextAlignment(.leading)

                    if let engineTitle = game.engineTitle {
                        Text(engineTitle)
                            .font(.caption2)
                            .foregroundStyle(.white.opacity(Alpha.textMuted))
                            .textShadow()
                            .lineLimit(1)
                    }
                }
                .padding(Spacing.md)
                .onGeometryChange(for: CGFloat.self) { proxy in
                    proxy.size.height
                } action: { newHeight in
                    titleHeight = newHeight
                }
            }
            .overlay { centerOverlay }
            .clipShape(.rect(cornerRadius: Radius.md))
            .contentShape([.interaction, .accessibility], .rect(cornerRadius: Radius.md))
        // NOTE: cardShadow lives at the GameLibraryView callsite,
        // not here. Applied AFTER zoomTransitionSource so the
        // transition source's clip doesn't crop the shadow.
    }

    private var underCard: some View {
        VStack(spacing: Spacing.sm) {
            heroSource(
                Color.clear
                    .aspectRatio(1, contentMode: .fit)
                    .overlay { artworkView }
                    .overlay { centerOverlay }
                    .clipShape(.rect(cornerRadius: Radius.md))
                    .contentShape([.interaction, .accessibility], .rect(cornerRadius: Radius.md))
            )

            VStack(spacing: Spacing.xxs) {
                Text(game.title)
                    .font(.caption)
                    .fontWeight(.medium)
                    .foregroundStyle(.primary)
                    .lineLimit(2)
                    .minimumScaleFactor(0.75)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)

                if let engineTitle = game.engineTitle {
                    Text(engineTitle)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
        }
    }

    @ViewBuilder
    private var centerOverlay: some View {
        // Dim the artwork a little for non-ready states so the
        // indicator stays readable on top of busy thumbnails.
        if game.status != .ready {
            Color.black.opacity(Scrim.light)
        }
        // Reading `importProgress` here (inside this card's body,
        // not the library's) is what keeps progress ticks scoped to
        // one card.
        GameStatusIndicator(
            kind: .resolve(
                status: game.status, progress: game.importProgress, paused: isPaused,
                backup: BackupBadges.shared.badge(of: game.id),
                backupProgress: {
                    BackupRunMonitor.shared.plan.fraction(
                        ofStream: BackupKeys.gameKey(containerFolderName: game.id))
                }),
            onStopImport: onStopImport,
            size: 36
        )
    }

    @ViewBuilder
    private var artworkView: some View {
        GameArtworkView(
            artworkPath: game.artworkPath,
            importing: game.status == .importing || game.status == .deleting,
            shimmer: game.justImported,
            onShimmerFinished: { game.justImported = false },
            reloadToken: game.artworkRevision
        )
    }
}

struct GameListRow: View {
    let game: GameEntry
    var isPaused: Bool = false
    var heroNamespace: Namespace.ID?
    var onStopImport: (() -> Void)?

    // Without a stable namespace, SwiftUI creates separate structural
    // branches and destroys/recreates GameArtworkView on status change,
    // losing @State (breaks the saturation animation).
    @Namespace private var fallbackNamespace

    var body: some View {
        HStack(spacing: Spacing.lg) {
            // Transition source id is suffixed with `-item` so this
            // row doesn't conflict with the "Continue playing" hero
            // card above the list, which registers the same game id
            // under a different suffix.
            GameArtworkView(
                artworkPath: game.artworkPath,
                placeholderIconSize: 16,
                size: AppSize.listArtwork,
                cornerRadius: Radius.sm,
                importing: game.status == .importing || game.status == .deleting,
                shimmer: game.justImported,
                onShimmerFinished: { game.justImported = false },
                reloadToken: game.artworkRevision
            )
            .zoomTransitionSource(
                id: "\(game.id)-item", in: heroNamespace ?? fallbackNamespace, cornerRadius: Radius.sm
            )
            .cardShadow()

            VStack(alignment: .leading, spacing: Spacing.xxs) {
                Text(game.title)
                    .font(.body)
                    .fontWeight(.medium)
                    .foregroundStyle(.primary)
                    .lineLimit(1)

                if let engineTitle = game.engineTitle {
                    Text(engineTitle)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }

            Spacer()

            GameStatusIndicator(
                kind: .resolve(
                    status: game.status, progress: game.importProgress, paused: isPaused,
                    backup: BackupBadges.shared.badge(of: game.id),
                    backupProgress: {
                        BackupRunMonitor.shared.plan.fraction(
                            ofStream: BackupKeys.gameKey(containerFolderName: game.id))
                    }),
                onStopImport: onStopImport
            )
        }
        .padding(.vertical, Self.verticalPadding)
        .contentShape(Rectangle())
    }

    private static let verticalPadding: CGFloat = 10
    /// The same gap on all sides of the artwork, inside the dividers.
    private static let ringGap = Spacing.md
    static var ringOutset: CGSize { CGSize(width: ringGap, height: ringGap - verticalPadding) }
}

/// Unified status badge used by both the grid card centerOverlay and the
/// list row trailing edge. Renders the circular glass background,
/// determinate/indeterminate progress ring (for imports), and the inner
/// icon (stop / play / pause / warning) as a coherent animated unit.
///
/// Takes a single `GameStatusIndicator.Kind` so the four mutually
/// exclusive display states are exhaustive at the type level. Callers
/// at the grid/list sites compute `.kind` from
/// `game.status` + `PauseManager.pausedGame`. Mixing those two
/// concerns into the enum here would muddle `GameStatus`, which only
/// knows about filesystem/import state, not about whether a session is
/// currently paused.
struct GameStatusIndicator: View {
    /// Exhaustive set of visual states. Paused is its own case
    /// (rather than a boolean on top of ready) so the `switch` in
    /// `innerIcon` and `indicatorBody` covers every branch without
    /// conditional flags.
    enum Kind: Hashable {
        case importing(progress: Double)
        case ready
        case paused
        case deleting
        case invalid
        /// A backup run uploads this game now, per 13.3. `progress`
        /// is `nil` until the run plan freezes, and the ring spins
        /// until then.
        case backingUp(progress: Double?)
        /// The game is ready and its backup carries one of the three
        /// marks of 13.3.
        case backupMark(BackupCardMark)
    }

    let kind: Kind
    var onStopImport: (() -> Void)?
    /// Overall diameter. All inner metrics (ring, icon, stop square)
    /// scale from this single value so the list (34pt) and card (56pt)
    /// sites both look proportional.
    var size: CGFloat = AppSize.toolbarButton

    @Environment(\.colorScheme) private var colorScheme

    private var ringSize: CGFloat { size * 0.82 }
    private var lineWidth: CGFloat { size * 0.079 }
    private var stopSize: CGFloat { size * 0.28 }
    private var iconFont: Font {
        size >= 44 ? .title3 : .caption
    }

    private var progress: Double {
        switch kind {
        case .importing(let value): return value
        case .backingUp(let value): return value ?? 0
        default: return 0
        }
    }

    /// Paused state gets an inverted scheme for emphasis: a light badge
    /// in dark mode and a dark badge in light mode. This makes it stand
    /// out against the surrounding glass/artwork without demanding
    /// attention, which would be wrong for a passive "paused" state.
    private var pausedForeground: Color {
        colorScheme == .dark ? .black : .white
    }
    private var pausedBackgroundTint: Color {
        colorScheme == .dark ? .white : .black
    }

    var body: some View {
        indicatorBody
            .frame(width: size, height: size)
            .animation(Motion.gentle, value: kind)
    }

    @ViewBuilder
    private var indicatorBody: some View {
        // Deleting shares the importing look: an indeterminate ring
        // (progress stays 0) around a glyph, inverted over the
        // artwork, but without a stop control, because a running
        // delete cannot be cancelled.
        let showsRing =
            kind == .deleting
            || {
                switch kind {
                case .importing, .backingUp: return true
                default: return false
                }
            }()
        let core = ZStack {
            // Ring + stop render white and blend with `.difference`
            // so the indicator auto-inverts against whatever's behind
            // it (library surface in list mode, artwork in grid mode).
            // CSS `mix-blend-mode: difference` equivalent.
            SpinnerRing(
                progress: progress,
                size: ringSize,
                lineWidth: lineWidth,
                tint: AnyShapeStyle(Color.white),
                trackOpacity: 0.2
            )
            .opacity(showsRing ? 1 : 0)
            .scaleEffect(showsRing ? 1 : 0.5)

            innerIcon
                .transition(.blurReplace)
        }

        switch kind {
        case .importing:
            // The blend would change the colors of the button's focus ring.
            core.blendMode(.difference)
                .overlay {
                    Button {
                        onStopImport?()
                    } label: {
                        Color.clear.contentShape(.circle)
                    }
                    .buttonStyle(EmpoPlainButtonStyle(ring: .circle))
                    .accessibilityLabel("Stop import")
                }
        case .deleting, .backingUp:
            core.blendMode(.difference)
        case .backupMark(let mark):
            core.glass(.regular, in: .circle)
                .overlay(alignment: .topTrailing) { markDot(mark) }
        case .paused:
            // Inverted scheme tint so the paused badge reads stronger
            // than the ambient ready state.
            core.glass(.regular.tint(pausedBackgroundTint), in: .circle)
        case .ready, .invalid:
            core.glass(.regular, in: .circle)
        }
    }

    @ViewBuilder
    private var innerIcon: some View {
        switch kind {
        case .importing:
            // White fill paired with the ring's `.blendMode(.difference)`
            // wrap above. Inverts against whatever's behind.
            RoundedRectangle(cornerRadius: 2.5)
                .fill(Color.white)
                .frame(width: stopSize, height: stopSize)
        case .ready:
            Image(systemName: "play.fill")
                .font(iconFont)
                .foregroundStyle(.primary)
                .accessibilityLabel("Ready to play")
        case .paused:
            Image(systemName: "pause.fill")
                .font(iconFont)
                .foregroundStyle(pausedForeground)
                .accessibilityLabel("Paused")
        case .deleting:
            // White fill paired with the `.difference` wrap, like the
            // stop square - but a glyph, not a button: no cancel.
            Image(systemName: "trash.fill")
                .font(.system(size: stopSize * 1.35, weight: .semibold))
                .foregroundStyle(Color.white)
                .accessibilityLabel("Deleting")
        case .invalid:
            Image(systemName: "exclamationmark.triangle.fill")
                .font(iconFont)
                .foregroundStyle(.warning)
                .accessibilityLabel("This game won't open")
        case .backingUp:
            // White paired with the `.difference` wrap above, like
            // the import stop square.
            Image(systemName: "play.fill")
                .font(iconFont)
                .foregroundStyle(Color.white)
        case .backupMark:
            Image(systemName: "play.fill")
                .font(iconFont)
                .foregroundStyle(.primary)
        }
    }

    /// The mark of 13.3 rides on the badge that is already there, so
    /// backup state claims no new space on the card.
    @ViewBuilder
    private func markDot(_ mark: BackupCardMark) -> some View {
        let dot = size * 0.3
        Group {
            switch mark {
            case .paused:
                Image(systemName: "pause.fill")
                    .font(.system(size: dot * 0.7, weight: .bold))
                    .foregroundStyle(Color.white)
                    .frame(width: dot, height: dot)
                    .background(Color.secondary, in: .circle)
            case .failed:
                Image(systemName: "exclamationmark")
                    .font(.system(size: dot * 0.7, weight: .bold))
                    .foregroundStyle(Color.white)
                    .frame(width: dot, height: dot)
                    .background(Color.red, in: .circle)
            case .stale:
                Circle()
                    .fill(Color.orange)
                    .frame(width: dot * 0.6, height: dot * 0.6)
                    .frame(width: dot, height: dot)
            }
        }
        .accessibilityLabel(mark.label)
    }
}

/// The three marks a ready card can carry, per SPEC 13.3. A game
/// that is backed up and current carries none, which is invariant 9.
enum BackupCardMark: Hashable {
    case paused
    case failed
    case stale

    var label: String {
        switch self {
        case .paused: return "Backup paused"
        case .failed: return "Backup failed"
        case .stale: return "Backup is out of date"
        }
    }
}

extension GameStatusIndicator.Kind {
    /// Helper for the common call shape: feed the file-system status,
    /// the live extraction progress, and the session-paused flag, get
    /// the right visual kind. Keeps the "paused only makes sense on
    /// ready" rule in one place. `progress` is only consulted for
    /// `.importing`. Callers pass `game.importProgress` and the read
    /// registers an Observation dependency precisely where the value
    /// is displayed.
    static func resolve(
        status: GameStatus,
        progress: Double,
        paused: Bool,
        backup: GameBackupBadge = .none,
        backupProgress: () -> Double? = { nil }
    ) -> Self {
        switch status {
        case .importing: return .importing(progress: progress)
        case .deleting: return .deleting
        case .invalid: return .invalid
        case .ready: break
        }
        // A paused session outranks every backup state, because the
        // player is one tap from the game.
        if paused { return .paused }
        switch backup {
        // Only an uploading card reads the run plan, so a byte tick
        // redraws that card and not the whole library.
        case .uploading: return .backingUp(progress: backupProgress())
        case .paused: return .backupMark(.paused)
        case .failed: return .backupMark(.failed)
        case .stale: return .backupMark(.stale)
        case .none: return .ready
        }
    }
}
