// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Mateo M. Additional terms apply: see ADDITIONAL-TERMS.md.

import SwiftUI
import UIKit

extension Notification.Name {
    /// A touch began anywhere in the window during play.
    static let gameAreaTouchBegan = Notification.Name("gameAreaTouchBegan")
}

private class AppRootViewController: UIViewController {

    private let hostingController: UIHostingController<RootView>

    init(rootView: RootView) {
        self.hostingController = UIHostingController(rootView: rootView)
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) not implemented")
    }

    override func loadView() {
        let v = UIView()
        v.backgroundColor = .clear
        view = v
    }

    override func viewDidLoad() {
        super.viewDidLoad()

        addChild(hostingController)
        // UIHostingController defaults to an opaque systemBackground.
        // Set clear + isOpaque=false so the SDL/ANGLE window under
        // AppWindow can show through during gameplay (PlayerView is
        // mostly clear).
        let hosted: UIView = hostingController.view
        hosted.backgroundColor = .clear
        hosted.isOpaque = false
        hosted.layer.isOpaque = false
        hosted.frame = view.bounds
        hosted.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        view.addSubview(hosted)
        hostingController.didMove(toParent: self)
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        // SwiftUI can reintroduce an opaque hosting background after
        // hierarchy updates. Keep the pass-through contract intact.
        let hosted: UIView = hostingController.view
        if hosted.backgroundColor != .clear || hosted.isOpaque {
            hosted.backgroundColor = .clear
            hosted.isOpaque = false
            hosted.layer.isOpaque = false
        }
    }

    override var supportedInterfaceOrientations: UIInterfaceOrientationMask {
        .allButUpsideDown
    }

    override var prefersStatusBarHidden: Bool {
        let phase = AppState.shared.phase
        guard phase == .playing else { return false }
        let size = view.bounds.size
        return size.width > size.height || AppWindow.currentSafeArea.sensorStripEdge(minWidth: 1) != nil
    }

    override func viewWillTransition(
        to size: CGSize, with coordinator: any UIViewControllerTransitionCoordinator
    ) {
        super.viewWillTransition(to: size, with: coordinator)
        setNeedsStatusBarAppearanceUpdate()
    }

    override var childForStatusBarHidden: UIViewController? { nil }
}

/// Single UIWindow that floats above SDL's window and hosts all app UI.
/// In library/loading mode: opaque, covers SDL.
/// In player mode: transparent, passes non-control touches through to SDL.
class AppWindow: UIWindow {

    private static var instance: AppWindow?
    private static var controllerFocusInput: ControllerFocusInput?

    /// The reasons that the overlay stays key while a game in the app
    /// plays.
    enum KeyClaim {
        case alert, info, keyboard, buttonEditor
    }

    private var keyClaims: Set<KeyClaim> = []

    override init(windowScene: UIWindowScene) {
        super.init(windowScene: windowScene)
        backgroundColor = .clear
        windowLevel = .normal + 1  // above SDL window
        isOpaque = false
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) not implemented")
    }

    override func safeAreaInsetsDidChange() {
        super.safeAreaInsetsDidChange()
        AppWindow.pushSafeAreaInsets()
    }

    /// The engine keeps a copy of the safe area. The user can rotate
    /// the device in the library, before any core is open, so this
    /// reads the live window and `EngineSessionCoordinator.openCore`
    /// calls it once the core is in.
    static func pushSafeAreaInsets() {
        guard EmpoCoreIsOpen() != 0, instance != nil else { return }
        let insets = currentSafeArea.gameArea
        gamecore_setSafeAreaInsets(
            Float(insets.top), Float(insets.bottom),
            Float(insets.leading), Float(insets.trailing)
        )
    }

    /// During gameplay, route hosting-layer hits using chrome rects
    /// published by `PlayerView`. `_UIHostingView` is hit-testable
    /// across the full window and owns every SwiftUI gesture, so view
    /// identity cannot distinguish empty game area from chrome.
    ///
    /// A presented sheet lives in its own `UITransitionView`, outside
    /// the root view. Its content is a `HostingView` too, so the rule
    /// stays limited to the root view tree. Before that limit, a sheet
    /// row over the game rect sent its tap to the game (iPad, where the
    /// Menu sheet sits over the game).
    override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
        let hit = super.hitTest(point, with: event)
        guard AppState.shared.phase == .playing else { return hit }
        guard let hit else { return nil }
        guard let rootView = rootViewController?.view, hit.isDescendant(of: rootView) else { return hit }

        let typeName = String(describing: type(of: hit))
        let isHostingLayer = typeName.contains("Hosting") || hit === rootView

        if isHostingLayer {
            if ChromeHitRegions.contains(point) {
                return hit
            }
            // The touchable game zone IS the visible game surface
            // (the engine publishes it on every layout change), so
            // letterbox/controls-zone taps never become game mouse
            // input. UIKit routes each touch sequence to the view
            // that received its begin, so drags that start inside
            // keep delivering after the finger leaves the surface.
            // An empty rect means not yet published (boot): stay
            // permissive.
            let gameRect = EngineState.shared.gameRect
            if gameRect.isEmpty || gameRect.contains(point) {
                return gameTouchTarget(at: point, with: event)
            }
            return hit
        }

        var view: UIView? = hit
        while let current = view {
            if current is UIControl {
                return hit
            }
            if let recognizers = current.gestureRecognizers, !recognizers.isEmpty {
                return hit
            }
            view = current.superview
        }
        return hit
    }

    /// The view Empo embedded is the engine's own top view, and the
    /// view that reads the touch can sit inside it. SFML puts its touch
    /// view in a container, and the container answers nothing, so a
    /// touch sent straight to it is lost. SDL's top view reads the touch
    /// itself and answers with itself here.
    private func gameTouchTarget(at point: CGPoint, with event: UIEvent?) -> UIView? {
        guard let gameView = GameProcessHost.gameView ?? GameViewEmbedder.embeddedView else { return nil }
        return gameView.hitTest(convert(point, to: gameView), with: event) ?? gameView
    }

    /// This includes the taps outside the game surface that the hosting
    /// view drops. A touch also hides the controller focus ring.
    override func sendEvent(_ event: UIEvent) {
        if event.type == .touches, event.allTouches?.contains(where: { $0.phase == .began }) == true {
            ControllerFocus.shared.deactivate()
            if AppState.shared.phase == .playing {
                NotificationCenter.default.post(name: .gameAreaTouchBegan, object: nil)
            }
        }
        super.sendEvent(event)
    }

    /// In the library and while a game loads, SwiftUI needs this window
    /// as the key window. During play, a game in the app needs the key
    /// window for its keys, so this window is key only while a claim
    /// holds it, and SDL would otherwise take the OK tap of an alert. A
    /// game in its own process shows in this window, and its scene gets
    /// the keys only while this window is key.
    override var canBecomeKey: Bool {
        let state = AppState.shared
        if state.shownError != nil { return true }
        if state.infoMessage != nil { return true }
        if state.phase != .playing { return true }
        if EngineSessionCoordinator.shared.runner != .app { return true }
        return !keyClaims.isEmpty
    }

    static var rootViewController: UIViewController? { instance?.rootViewController }

    static var hostView: UIView? { instance?.rootViewController?.view }

    static var currentScreenBounds: CGRect {
        instance?.windowScene?.screen.bounds ?? .zero
    }

    /// Rects that the system draws over, in root view space: on the
    /// closed iPhone Duo, the camera and the status bar block at the
    /// top of the sensor strip. `statusBarFrame` reports a 2-point bar
    /// there, so this is the only source for the block's bottom edge.
    static var occludedRects: [CGRect] {
        guard #available(iOS 27.1, *), let view = hostView else { return [] }
        return view.reservedRegions(kind: .occlusion).map(\.frame)
    }

    static var currentSafeArea: EdgeInsets {
        guard let window = instance else { return .init() }
        let insets = window.safeAreaInsets
        return EdgeInsets(
            top: insets.top, leading: insets.left, bottom: insets.bottom, trailing: insets.right)
    }

    static var canvas: ScreenCanvas? {
        guard let window = instance else { return nil }
        return ScreenCanvas(size: window.bounds.size, safeArea: currentSafeArea)
    }

    static func claimKey(_ claim: KeyClaim) {
        guard let window = instance else { return }
        window.keyClaims.insert(claim)
        window.makeKey()
    }

    /// The game gets the key window back when the last claim goes.
    static func releaseKey(_ claim: KeyClaim) {
        guard let window = instance, window.keyClaims.remove(claim) != nil else { return }
        if window.keyClaims.isEmpty {
            resignKeyToGame()
        }
    }

    /// Gives key-window status back to the game after the overlay
    /// gives up `canBecomeKey` (e.g. loading -> playing).
    ///
    /// A game in its own process shows in this window, so the overlay
    /// stays key and only ends editing.
    ///
    /// Never hand key status to a keyboard window. Once the system
    /// keyboard has shown, its `UITextEffectsWindow` joins
    /// `scene.windows`, and making it key while the keyboard
    /// dismisses briefly wakes the keyboard's own UI (the Memoji
    /// stickers splash with its "Continue" button).
    static func resignKeyToGame() {
        guard let overlay = instance, let scene = overlay.windowScene else { return }
        guard EngineSessionCoordinator.shared.runner == .app else {
            overlay.endEditing(true)
            return
        }
        let candidates = scene.windows.filter { window in
            guard window !== overlay else { return false }
            let className = String(describing: type(of: window))
            return !className.contains("TextEffects") && !className.contains("Keyboard")
        }
        let sdl = candidates.first { String(describing: type(of: $0)).contains("SDL") }
        (sdl ?? candidates.first)?.makeKey()
    }

    /// `EmpoSceneDelegate` calls this once at app startup when UIKit
    /// connects the primary `UIWindowScene`.
    /// Checks for an active scene first, otherwise waits for one.
    /// During crash recovery, accepts any connected scene so the
    /// alert can appear without user interaction.
    @objc static func install() {
        install(in: nil)
    }

    /// Installs the SwiftUI overlay window. Pass the scene from
    /// `scene(_:willConnectTo:)` when available, so we do not wait
    /// for `foregroundActive` before the library shell can appear.
    @objc static func install(in preferredScene: UIWindowScene?) {
        if instance != nil {
            return
        }

        if let preferredScene {
            createWindow(in: preferredScene)
            return
        }

        let recovering = AppState.shared.pendingCrashRecovery

        for scene in UIApplication.shared.connectedScenes {
            if let windowScene = scene as? UIWindowScene,
                recovering || scene.activationState == .foregroundActive
            {
                createWindow(in: windowScene)
                return
            }
        }

        NotificationCenter.default.addObserver(
            forName: UIScene.didActivateNotification,
            object: nil,
            queue: .main
        ) { note in
            guard instance == nil,
                let scene = note.object as? UIWindowScene
            else { return }
            createWindow(in: scene)
        }
    }

    private static func createWindow(in scene: UIWindowScene) {
        let window = AppWindow(windowScene: scene)
        window.frame = scene.screen.bounds

        let rootView = RootView()
        let vc = AppRootViewController(rootView: rootView)
        window.rootViewController = vc

        window.makeKeyAndVisible()
        instance = window

        pushSafeAreaInsets()

        window.overrideUserInterfaceStyle = AppSettings.shared.theme.userInterfaceStyle

        // Brand tint for UIKit-backed elements (alerts, action sheets)
        window.tintColor = UIColor(.brand)

        observePhase(window: window)
        observeTheme(window: window)
        applyOverlayPresentationMode(window: window)
        startControllerFocus(in: window)
    }

    private static func startControllerFocus(in window: AppWindow) {
        let focus = ControllerFocus.shared
        focus.window = window
        // A unit test drives snapshot pads in this host app, and their
        // presses must not act on its screen.
        guard ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] == nil else { return }
        let input = ControllerFocusInput(focus: focus) { [weak window] in
            // A game in front owns the controller until a sheet opens
            // over it.
            guard AppState.shared.phase != .playing || focus.hasScopeOverRoot else { return false }
            return !ControllerFocusUIKit.showsAlert(in: window)
        }
        input.start()
        controllerFocusInput = input
    }

    private static func observePhase(window: AppWindow) {
        withObservationTracking {
            _ = AppState.shared.phase
        } onChange: { [weak window] in
            Task { @MainActor in
                if let window {
                    applyOverlayPresentationMode(window: window)
                    window.rootViewController?.setNeedsUpdateOfSupportedInterfaceOrientations()
                    window.rootViewController?.setNeedsStatusBarAppearanceUpdate()
                    observePhase(window: window)
                }
            }
        }
    }

    /// Keep AppWindow visible. Reparent the game view of a game in the
    /// app here while the game plays, so one UIWindow owns the
    /// compositing stack. GameProcessHost puts the view of a game
    /// process here itself.
    private static func applyOverlayPresentationMode(window: AppWindow) {
        let playing = AppState.shared.phase == .playing
        let inApp = EngineSessionCoordinator.shared.runner == .app

        if playing {
            window.isHidden = false
            window.isOpaque = false
            window.backgroundColor = .clear
            window.layer.isOpaque = false
            if let root = window.rootViewController?.view {
                clearPassThroughBackdrop(in: root)
            }
            if inApp {
                GameViewEmbedder.embedWithRetry()
            }
        } else {
            GameViewEmbedder.detach()
            window.isHidden = false
            window.isOpaque = false
            window.backgroundColor = .clear
            window.layer.isOpaque = false
            if let root = window.rootViewController?.view {
                clearPassThroughBackdrop(in: root)
                // `paintRootForZoom` painted the root at the tap.
                // Leave that paint alone while the game loads, and
                // clear it once the app is back at the library, so
                // the pause never fades the library in over it.
                if AppState.shared.phase == nil {
                    root.backgroundColor = .clear
                }
            }
        }
    }

    /// Paints the root before the library pushes a game.
    ///
    /// The zoom transition scales the library down and rounds it
    /// with a radius on the root layer. A radius rounds the
    /// background of that layer alone, and a cleared root has none,
    /// so the library kept square corners. The transition reads the
    /// layer as it stands at the push, so the paint must land before
    /// it and not on the phase change, which comes one hop later.
    /// Clipping instead of painting does not work: the transition
    /// sets `masksToBounds` itself.
    static func paintRootForZoom() {
        hostView?.backgroundColor = .systemBackground
    }

    /// Strip opaque UIKit backdrops SwiftUI installs on hosting views.
    private static func clearPassThroughBackdrop(in view: UIView) {
        let typeName = String(describing: type(of: view))
        if typeName.contains("Hosting") {
            view.backgroundColor = .clear
            view.isOpaque = false
            view.layer.isOpaque = false
        }
        for subview in view.subviews {
            clearPassThroughBackdrop(in: subview)
        }
    }

    private static func observeTheme(window: AppWindow) {
        withObservationTracking {
            _ = AppSettings.shared.theme
        } onChange: { [weak window] in
            Task { @MainActor in
                window?.overrideUserInterfaceStyle = AppSettings.shared.theme.userInterfaceStyle
                if let window { observeTheme(window: window) }
            }
        }
    }
}

extension EdgeInsets {
    /// The closed iPhone Duo keeps its camera and status bar in a
    /// strip on one side edge (trailing 84, bottom 34). The open Duo
    /// has its camera at the top when upright, and on its side it
    /// insets both side edges the same, like any iPhone.
    func sensorStripEdge(minWidth: CGFloat) -> HorizontalEdge? {
        if leading == 0 && trailing >= minWidth { return .trailing }
        if trailing == 0 && leading >= minWidth { return .leading }
        return nil
    }

    /// The game draws under the sensor strip. The status bar hides
    /// during play there, so only the camera stays over the strip.
    var gameArea: EdgeInsets {
        switch sensorStripEdge(minWidth: 1) {
        case .leading: EdgeInsets(top: top, leading: 0, bottom: bottom, trailing: trailing)
        case .trailing: EdgeInsets(top: top, leading: leading, bottom: bottom, trailing: 0)
        case nil: self
        }
    }
}

/// The status icons center under the camera, not on the strip's middle
/// (closed Duo: camera and icons at x 418, strip middle at 424). The
/// camera is the smallest occluded rect in the strip.
func sensorStripColumnX(strip: CGRect, occluded: [CGRect]) -> CGFloat {
    occluded.filter { strip.contains($0) }.min { $0.width * $0.height < $1.width * $1.height }?.midX
        ?? strip.midX
}
