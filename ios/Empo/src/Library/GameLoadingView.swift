// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Mateo M. Additional terms apply: see ADDITIONAL-TERMS.md.

import SwiftUI

struct GameLoadingView: View {
    enum Mode { case loading, resuming }

    let game: GameEntry
    /// True once the play session settled. The view stays pushed, so
    /// the pause can pop it and play the zoom in reverse, but it
    /// draws nothing: the Ken Burns pan and the container fill would
    /// otherwise composite over the embedded game view.
    let dormant: Bool
    @Environment(\.appState) private var appState
    @Environment(\.engineState) private var engineState
    @Environment(\.pauseManager) private var pauseManager

    /// Fixed when the view is pushed. A resume leaves the phase nil
    /// until the zoom ends, and a lost snapshot must not turn it into
    /// a loading screen.
    @State private var mode: Mode

    init(game: GameEntry, dormant: Bool, mode: Mode) {
        self.game = game
        self.dormant = dormant
        _mode = State(initialValue: mode)
    }

    @State private var kenBurns = false
    @State private var appearedAt: ContinuousClock.Instant?

    /// Slight zoom-in that kicks in when the engine finishes loading.
    /// Stacks on top of the slow Ken Burns pan and hints that the
    /// handoff to live gameplay is imminent.
    @State private var readyZoom = false
    private static let readyZoomScale: CGFloat = 1.08

    /// Way out while loading: after a short delay, a Cancel control
    /// appears so the user can get out when a game hangs during
    /// boot (common with broken Win32 DLL dependencies or bad scripts).
    @State private var cancelVisible = false
    private static let cancelAppearDelay: Duration = .seconds(7)

    /// Same source image as the Game Info sheet's banner. By design
    /// banner == loading-view backdrop (only darker + blurred), so
    /// banner-less games show the placeholder on both surfaces and
    /// banner-having games see their banner in both places. Loaded
    /// in `loadBannerImage` (metadata read + decode both touch disk,
    /// which doesn't belong in a body evaluation).
    @State private var bannerImage: UIImage?

    private func loadBannerImage() async {
        guard let container = game.container else {
            bannerImage = nil
            return
        }
        let path = await Task.detached(priority: .userInitiated) {
            GameMetadata.load(from: container).customBannerPath(in: container)
        }.value
        if Task.isCancelled { return }
        guard let path else {
            bannerImage = nil
            return
        }
        // thumbnail() awaits a detached task that survives task
        // cancellation, so a cancelled run can resume late. Drop its
        // result instead of clobbering a newer task's banner.
        let image = await ImageCache.shared.thumbnail(
            for: path, maxPixelSize: ImageCache.PixelBudget.hero)
        if Task.isCancelled { return }
        bannerImage = image
    }

    /// Once gameplay starts, render nothing opaque. The banner/scrim
    /// and NavigationStack container fill would otherwise sit above
    /// the SDL window inside AppWindow (device compositing).
    private var isPlayingPhase: Bool { appState.phase == .playing }

    private var isEnded: Bool {
        if case .ended = appState.phase { return true }
        return false
    }

    var body: some View {
        ZStack {
            // A full-size clear layer, so the pushed view keeps its
            // frame while it is dormant. The pop needs that frame to
            // animate from.
            Color.clear.ignoresSafeArea()

            if !dormant {
                Group {
                    // Keep banner/scrim mounted through the playing handoff so
                    // RootView's opacity fade has something to dissolve. Clear
                    // only the NavigationStack container fill. An opaque
                    // UIKit backdrop would otherwise flash black under the fade.
                    Color.black.ignoresSafeArea()
                        .opacity(isPlayingPhase ? 0 : 1)

                    switch mode {
                    case .resuming where !isEnded: resumeContent
                    case .loading, .resuming: loadingContent
                    }
                }
                // The pause wakes this content inside an animation.
                // The default insertion is a fade, which shows as a
                // black gap over the game before the snapshot lands.
                .transition(.identity)
            }
        }
        .navigationBarBackButtonHidden(true)
        .toolbar(.hidden, for: .navigationBar)
        .toolbarBackground(.hidden, for: .navigationBar)
        .navigationBackground(isPlayingPhase ? .clear : .black)
        // The pause sets the phase inside an animation. The black
        // must not fade in with it: `AppWindow` paints the root
        // background for the zoom transition, and a fade shows that
        // background as a flash while the game view is already
        // gone. The library fades as one unit in `RootView`, so
        // an instant switch here has no cost on the way in.
        .animation(nil, value: isPlayingPhase)
        .task(id: game.id) { await loadBannerImage() }
    }

    private var loadingContent: some View {
        ZStack {
            bannerBackground

            VStack(spacing: Spacing.xl) {
                if case .ended(let clean, let started) = appState.phase {
                    endedContent(clean: clean, started: started)
                } else {
                    Text(game.title)
                        .font(.title)
                        .fontWeight(.bold)
                        .foregroundStyle(.white)
                        .multilineTextAlignment(.center)
                        .centeredMessageWidth()

                    ProgressView()
                        .progressViewStyle(.circular)
                        .tint(.white)
                        .scaleEffect(1.2)
                        .accessibilityLabel("Loading game")
                }
            }
        }
        .overlay(alignment: .bottom) {
            // Using `.overlay` instead of `.safeAreaInset` so appearing
            // the button doesn't shrink the ZStack's content box. The
            // aspect-fill artwork behind would otherwise recompute its
            // frame and pan visibly when the button fades in.
            cancelButton
        }
        .centeredOnScreen()
        .onAppear {
            appearedAt = .now
            withAnimation(.linear(duration: 20).repeatForever(autoreverses: true)) {
                kenBurns = true
            }
        }
        .task {
            try? await Task.sleep(for: Self.cancelAppearDelay)
            withAnimation(Motion.gentle) {
                cancelVisible = true
            }
        }
        .onChange(of: appState.engineReady) { _, ready in
            guard ready else { return }
            // Slow zoom-in as a visual cue that the game is imminent.
            // Runs independently from the phase transition below so it
            // starts immediately and plays through the handoff.
            withAnimation(.spring(duration: 0.8, bounce: 0.0)) {
                readyZoom = true
            }
            let elapsed = appearedAt.map { ContinuousClock.now - $0 } ?? .seconds(1)
            let t = min(elapsed / .seconds(1), 1.0)
            let duration = 0.15 + t * 0.15
            withAnimation(.spring(duration: duration, bounce: 0)) {
                appState.phase = .playing
            }
            AppWindow.resignKeyToGame()
        }
    }

    private func endedContent(clean: Bool, started: Bool) -> some View {
        VStack(spacing: Spacing.md) {
            Text(endedTitle(clean: clean, started: started))
                .font(.title)
                .fontWeight(.bold)
                .foregroundStyle(.white)
                .multilineTextAlignment(.center)
                .centeredMessageWidth()

            if !clean {
                messageLine(
                    started
                        ? "Empo hit a problem while running this game."
                        : "Empo hit a problem while loading this game.")
            }
            if appState.canLeaveEndedGame {
                Button("Back to Library") { appState.leaveEndedGame() }
                    .buttonStyle(.primary)
                    .padding(.top, Spacing.md)
            } else {
                messageLine("To play again, close Empo from the app switcher, then open it again.")
            }
            if !clean, let report = GameReport.last, report.isShareable {
                ShareLink(item: report, preview: SharePreview("\(AppInfo.name) report for \(game.title)")) {
                    Label("Share Report", systemImage: "square.and.arrow.up")
                }
                .buttonStyle(.secondary)
            }
            if !clean {
                reportLine
            }
        }
        .padding(.horizontal, Spacing.xl)
        .transition(.opacity)
    }

    private func endedTitle(clean: Bool, started: Bool) -> LocalizedStringResource {
        if clean {
            return LocalizedStringResource(
                "\(game.title) closed", comment: "The placeholder is the game's name.")
        }
        if started {
            return LocalizedStringResource(
                "\(game.title) stopped",
                comment: "The game ended because of a problem. The placeholder is the game's name.")
        }
        return LocalizedStringResource(
            "\(game.title) didn't start", comment: "The placeholder is the game's name.")
    }

    private func messageLine(_ text: LocalizedStringResource) -> some View {
        Text(text)
            .font(.system(size: 15))
            .foregroundStyle(.white.opacity(0.85))
            .multilineTextAlignment(.center)
            .centeredMessageWidth()
    }

    // The GitHub link routes to the issues page since that is
    // where the user can act on "this keeps happening":
    // filing a bug report, not browsing the repo.
    private var reportLine: some View {
        Text(
            "If this keeps happening, \(Text("[report it on GitHub](\(GitInfo.issuesURL))", comment: "A Markdown link. Translate the words in brackets. Keep the placeholder in parentheses as it is.").foregroundColor(.brand)).",
            comment: "The placeholder is the link \"report it on GitHub\"."
        )
        .font(.system(size: 15))
        .foregroundStyle(.white.opacity(0.85))
        .multilineTextAlignment(.center)
        .controllerFocusLink(URL(string: GitInfo.issuesURL))
        .centeredMessageWidth()
        .tint(.brand)
    }

    @ViewBuilder
    private var cancelButton: some View {
        // Suppress the hint once an error alert is presenting or the
        // game ended: the screen already tells the user what to do, so
        // the "if loading is stuck..." line only clutters it.
        if cancelVisible && appState.shownError == nil && !isEnded {
            if appState.isBeforeCore || EngineSessionCoordinator.shared.canEndGame {
                Button("Stop Loading") { appState.cancelLoading() }
                    .buttonStyle(.secondary)
                    .padding(.horizontal, Spacing.xl)
                    .padding(.bottom, Spacing.xl)
                    .transition(.opacity.combined(with: .offset(y: 8)))
            } else {
                // A static label, not a button. A Ruby game in the app
                // can't stop, and an app may not close itself: App
                // Store guideline 2.5.1 forbids it. So the label tells
                // the user to close Empo from the app switcher, which
                // is the way iOS allows. See
                // `ios/Empo/docs/multi-session.md`.
                Text("If loading is stuck, close Empo from the app switcher, then reopen it.")
                    .font(.system(size: 14))
                    .foregroundStyle(.white.opacity(0.8))
                    .multilineTextAlignment(.center)
                    .centeredMessageWidth()
                    .padding(.bottom, Spacing.xl)
                    .transition(.opacity.combined(with: .offset(y: 8)))
            }
        }
    }

    // The SDL window can't participate in SwiftUI transitions, so
    // the pause snapshot is placed as a static double at the exact
    // gameRect position. Once the hero animation finishes, AppState
    // flips to .playing and live SDL rendering takes over.
    @ViewBuilder
    private var resumeContent: some View {
        if let snapshot = pauseManager.pauseSnapshot {
            PauseSnapshotOverlay(snapshot: snapshot, rect: engineState.gameRect)
                .ignoresSafeArea()
        }
    }

    @ViewBuilder
    private var bannerBackground: some View {
        if let banner = bannerImage {
            let kenBurnsScale: CGFloat = kenBurns ? 1.15 : 1.05
            let finalScale = kenBurnsScale * (readyZoom ? Self.readyZoomScale : 1)
            // No explicit `.frame` here: `.aspectRatio(.fill)` on a
            // resizable image inside a ZStack already proposes the
            // parent's full size. `.clipped()` would tame overflow
            // but would also create a separate raster that breaks
            // the subsequent `.blur` (the blur kernel sees a hard
            // edge instead of the overflowing pixels and visibly
            // desaturates).
            Image(uiImage: banner)
                .resizable()
                .aspectRatio(contentMode: .fill)
                .scaleEffect(finalScale)
                .offset(x: kenBurns ? 10 : -10, y: kenBurns ? -8 : 8)
                .ignoresSafeArea()
                .blur(radius: 20)
                .overlay(Color.black.opacity(Scrim.medium))
        } else {
            // No banner: fall through to the unified placeholder
            // (gradient + Empo mark). The Game Info
            // sheet's banner uses the same fallback so the two
            // surfaces match. This view only blurs and darkens the
            // result. Skip the Ken Burns / blur path here because
            // the placeholder gradient is already soft and a blur
            // would only muddy it. A scrim still goes on top so
            // the foreground title text keeps contrast.
            ZStack {
                GameArtworkView(
                    artworkPath: nil,
                    placeholderIconSize: 96,
                    shimmer: false
                )
                Color.black.opacity(Scrim.medium)
            }
            .ignoresSafeArea()
        }
    }
}
