// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Mateo M. Additional terms apply: see ADDITIONAL-TERMS.md.

import AppKit
import GameProbe
import SwiftUI
import os

/// Runs one game: starts its core, and owns its window and menus. Empo
/// starts one Empo Player process for each game.
@MainActor
final class PlayerAppDelegate: NSObject, NSApplicationDelegate, NSMenuItemValidation {
    private let launch: PlayerLaunch
    private nonisolated let messages: OSAllocatedUnfairLock<FileHandle>
    private let liveChanges: FileHandle
    private var window: NSWindow
    private let pausedOverlay = PausedOverlay()
    private let controllers: ControllerInputManager
    private var aspectRatio: CGFloat?
    var isPaused: Bool { !dialogs.pauseReasons.isEmpty }
    let actions: PlayerActionRegistry
    private let dialogs = PlayerDialogs()
    private lazy var controllerFocusInput = SDLControllerFocusInput(focus: .shared) { [unowned self] in
        isGameCovered
    }
    private var gameEnded = false
    private var reportedError = false
    private var quits = false
    private var adoptedGame = false
    private var endSources: [any DispatchSourceProtocol] = []

    init(launch: PlayerLaunch, messages: FileHandle, liveChanges: FileHandle) {
        self.launch = launch
        self.messages = OSAllocatedUnfairLock(initialState: messages)
        self.liveChanges = liveChanges
        window = Self.makeWindow(title: launch.title)
        let keys = HeldKeys<KeyHolder>(send: { scancode, pressed in
            gamecore_injectKeyEvent(scancode, pressed ? 1 : 0)
        })
        actions = PlayerActionRegistry(
            engine: PlayerEngine(
                fastForwardMultiplier: { Int(gamecore_getFastForwardMultiplier()) },
                setFastForwardMultiplier: { gamecore_setFastForwardMultiplier(Int32($0)) },
                setCheatsEnabled: { gamecore_setCheatsEnabled($0) },
                tapKey: { keys.tap($0, holdMilliseconds: $1, by: .touch("tap")) }))
        controllers = ControllerInputManager(keys: keys)
    }

    private var context: UnsafeMutableRawPointer { Unmanaged.passUnretained(self).toOpaque() }

    private nonisolated static func delegate(_ context: UnsafeMutableRawPointer?) -> PlayerAppDelegate? {
        context.map { Unmanaged<PlayerAppDelegate>.fromOpaque($0).takeUnretainedValue() }
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        if let iconPath = launch.iconPath, let icon = NSImage(contentsOfFile: iconPath) {
            NSApp.applicationIconImage = icon
        }
        endWithEmpo()
        dialogs.changed = { [unowned self] in updateGameInput() }
        NotificationCenter.default.addObserver(
            self, selector: #selector(sheetEnded), name: NSWindow.didEndSheetNotification, object: nil)
        addDialogsHost()
        prepareGame()
        actions.pauseMenu = { [weak self] in self?.togglePause(nil) }
        actions.moreMenu = { [weak self] in self?.showMenu() }
        actions.runtime.bind(
            fastForwardMultiplier: launch.live.fastForwardMultiplier, cheatsAvailable: launch.supportsCheats)
        NSApp.mainMenu = PlayerMenu.make(
            gameTitle: launch.title, fastForward: actions.runtime.fastForwardMultiplier,
            cheats: actions.isAvailable(EmpoActionCatalog.toggleCheats))
        NSApp.windowsMenu = NSApp.mainMenu?.item(withTag: PlayerMenu.windowMenuTag)?.submenu
        controllers.actionHandler = { [weak self] action, pressed in
            self?.handleAction(action, pressed: pressed) ?? false
        }
        applyBindings(launch.live.bindingLayers)
        // SDL's first scan for controllers runs the main run loop. With
        // the game queued, that run loop would start the game inside the
        // scan, and the game holds the main thread until it ends.
        #if DEBUG
        UITestVirtualController.connectIfRequested()
        #endif
        controllers.start()
        controllerFocusInput.start()
        runGame()
        readLiveChanges()
        NSApp.activate()
    }

    private func applyBindings(_ layers: [BindingMap]) {
        controllers.updateResolvedMap(BindingResolver.resolveRuntime(layers: layers).elements)
    }

    private func readLiveChanges() {
        Task { [weak self, liveChanges] in
            do {
                for try await line in liveChanges.bytes.lines {
                    do {
                        self?.apply(try JSONDecoder().decode(PlayerLiveSettings.self, from: Data(line.utf8)))
                    } catch {
                        NSLog("[player] cannot read the settings change: %@", "\(error)")
                    }
                }
            } catch {
                NSLog("[player] cannot read settings changes from Empo: %@", "\(error)")
            }
        }
    }

    private func apply(_ live: PlayerLiveSettings) {
        guard !gameEnded else { return }
        SDLControllers.shared.add(mappings: live.controllerMappings)
        applyBindings(live.bindingLayers)
        guard live.fastForwardMultiplier != actions.runtime.fastForwardMultiplier else { return }
        actions.runtime.reconcile(fastForwardMultiplier: live.fastForwardMultiplier)
        if let bar = NSApp.mainMenu { PlayerMenu.update(bar, fastForward: live.fastForwardMultiplier) }
    }

    private static func makeWindow(title: String) -> NSWindow {
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 960, height: 720),
            styleMask: [.titled, .closable, .miniaturizable, .resizable],
            backing: .buffered, defer: false)
        window.title = title
        window.backgroundColor = .black
        window.collectionBehavior = [.fullScreenPrimary]
        window.tabbingMode = .disallowed
        window.isReleasedWhenClosed = false
        window.contentView = NSView()
        window.center()
        return window
    }

    /// Ends the game when Empo quits it with SIGTERM, and when Empo
    /// itself ends, also by a crash or a force quit.
    private func endWithEmpo() {
        // Without this, SIGTERM ends the process before the source below
        // can close the game. A kqueue signal source still sees a signal
        // that the process ignores, or that SDL blocks in its threads.
        signal(SIGTERM, SIG_IGN)
        let endNow = { @Sendable [killsGame = launch.canKillSession] in
            Self.end(status: 128 + SIGTERM, killsGame: killsGame)
        }
        let terminationSignal = DispatchSource.makeSignalSource(signal: SIGTERM, queue: .global())
        terminationSignal.setEventHandler(handler: endNow)
        let parentExit = DispatchSource.makeProcessSource(
            identifier: getppid(), eventMask: .exit, queue: .global())
        parentExit.setEventHandler(handler: endNow)
        endSources = [terminationSignal, parentExit]
        endSources.forEach { $0.resume() }
        // When Empo ended before the source above existed, launchd
        // (pid 1) is already the parent, and its exit never comes.
        if getppid() == 1 { endNow() }
    }

    private func prepareGame() {
        gamecore_setLauncherIdentity("empo", AppInfo.version)
        gamecore_setCABundlePath(launch.caBundlePath)
        GameCoreLaunch.configure(
            settings: launch.settings,
            userDataDirectory: launch.userDataDirectory,
            fontsDirectory: launch.fontsDirectory,
            verticalAlignment: launch.verticalAlignment,
            debugLogPath: launch.debugLogPath)
        gamecore_setEngineTerminatedCallback(
            { context in
                DispatchQueue.main.async {
                    MainActor.assumeIsolated { PlayerAppDelegate.delegate(context)?.engineTerminated() }
                }
            }, context)
        gamecore_setGameRectChangedCallback(
            { _, _, width, height, context in
                DispatchQueue.main.async {
                    MainActor.assumeIsolated {
                        PlayerAppDelegate.delegate(context)?.gameRectChanged(width: width, height: height)
                    }
                }
            }, context)
        gamecore_setErrorMessageCallback(
            { message, context in
                let text = message.map { String(cString: $0) }
                DispatchQueue.main.async {
                    MainActor.assumeIsolated { PlayerAppDelegate.delegate(context)?.showError(text) }
                }
            }, context)
        gamecore_setInfoMessageCallback(
            { message, context in
                let text = message.map { String(cString: $0) } ?? ""
                DispatchQueue.main.async {
                    MainActor.assumeIsolated { PlayerAppDelegate.delegate(context)?.showInfo(text) }
                }
            }, context)
        // A game error can end this process right after a save load, so
        // the engine thread writes the save events at once.
        gamecore_setSaveEventCallback(
            { event, detail, context in
                let text = detail.map { String(cString: $0) } ?? ""
                switch event {
                case GAMECORE_SAVE_LOAD: PlayerAppDelegate.delegate(context)?.send(.saveLoaded)
                case GAMECORE_SAVE_REPAIRED: PlayerAppDelegate.delegate(context)?.send(.saveRepaired(text))
                case GAMECORE_WINDOWS_FUNCTION_MISSING:
                    PlayerAppDelegate.delegate(context)?.send(.windowsFunctionMissing(text))
                case GAMECORE_SAVE_RESUMED_AFTER_STOP, GAMECORE_SAVE_TITLE_AFTER_STOP:
                    let atTitle = event == GAMECORE_SAVE_TITLE_AFTER_STOP
                    PlayerAppDelegate.delegate(context)?.send(.gameRestarted(atTitle: atTitle, stop: text))
                    DispatchQueue.main.async {
                        MainActor.assumeIsolated {
                            PlayerAppDelegate.delegate(context)?.show(
                                .info(getGameRestartMessage(atTitle: atTitle)))
                        }
                    }
                default: break
                }
            }, context)
    }

    private func runGame() {
        RunLoop.main.perform { [launch] in
            GameCoreLaunch.run(gamePath: launch.gamePath)
        }
        RunLoop.main.perform { [self] in
            MainActor.assumeIsolated { adoptGame() }
        }
    }

    /// The MV/MZ and EasyRPG cores give a view, which goes in this app's
    /// window. The mkxp core gives the NSWindow that SDL made for it. SDL
    /// keeps that window's delegate, and reads its size from that window.
    private func adoptGame() {
        guard !adoptedGame, let pointer = gamecore_getGameWindow() else { return }
        switch Unmanaged<AnyObject>.fromOpaque(pointer).takeUnretainedValue() {
        case let gameWindow as NSWindow:
            window.close()
            window = gameWindow
            window.title = launch.title
            // SFML makes the PSDK window without these, and a window that
            // cannot resize cannot go full screen.
            window.styleMask.formUnion([.resizable, .miniaturizable])
            window.collectionBehavior.insert(.fullScreenPrimary)
            window.tabbingMode = .disallowed
            // A dialog that is open on the closed window shows again here.
            // In a host that moved with it, its answer would do nothing.
            addDialogsHost()
        case let view as NSView:
            guard let content = window.contentView else { return }
            view.frame = content.bounds
            view.autoresizingMask = [.width, .height]
            content.addSubview(view)
            window.makeFirstResponder(Self.firstKeyView(in: view) ?? view)
            window.makeKeyAndOrderFront(nil)
        default:
            NSLog("[player] the core's game window is neither an NSWindow nor an NSView")
            return
        }
        adoptedGame = true
        if let content = window.contentView {
            pausedOverlay.frame = content.bounds
            pausedOverlay.autoresizingMask = [.width, .height]
            pausedOverlay.isHidden = !isPaused
            content.addSubview(pausedOverlay)
        }
        let close = window.standardWindowButton(.closeButton)
        close?.target = self
        close?.action = #selector(closeGame(_:))
        let center = NotificationCenter.default
        center.addObserver(
            self, selector: #selector(windowDidMiniaturize(_:)), name: NSWindow.didMiniaturizeNotification,
            object: window)
        center.addObserver(
            self, selector: #selector(windowDidDeminiaturize(_:)),
            name: NSWindow.didDeminiaturizeNotification,
            object: window)
        center.addObserver(
            self, selector: #selector(windowWillEnterFullScreen(_:)),
            name: NSWindow.willEnterFullScreenNotification,
            object: window)
        center.addObserver(
            self, selector: #selector(windowWillExitFullScreen(_:)),
            name: NSWindow.willExitFullScreenNotification,
            object: window)
        center.addObserver(
            self, selector: #selector(windowDidExitFullScreen(_:)),
            name: NSWindow.didExitFullScreenNotification,
            object: window)
    }

    private static func firstKeyView(in view: NSView) -> NSView? {
        for subview in view.subviews {
            if subview.acceptsFirstResponder { return subview }
            if let found = firstKeyView(in: subview) { return found }
        }
        return nil
    }

    // MARK: - Window size

    private func gameRectChanged(width: Float, height: Float) {
        // The mkxp core makes its window while it starts, and sends the
        // first game rect once that window exists.
        adoptGame()
        guard width > 0, height > 0 else { return }
        let ratio = CGFloat(width / height)
        if let aspectRatio, abs(aspectRatio - ratio) < 0.01 { return }
        let isFirstRect = aspectRatio == nil
        aspectRatio = ratio
        if launch.fixedAspectRatio {
            window.contentAspectRatio = NSSize(width: CGFloat(width), height: CGFloat(height))
        }
        // With the ratio free, the core reports a picture the size of the
        // window, so a resize here would undo the user's own resize.
        guard launch.fixedAspectRatio || isFirstRect, !window.styleMask.contains(.fullScreen) else { return }
        let visible = (window.screen ?? NSScreen.main)?.visibleFrame.size ?? NSSize(width: 1280, height: 800)
        var size = NSSize(width: visible.height * 0.75 * ratio, height: visible.height * 0.75)
        if size.width > visible.width * 0.9 {
            size = NSSize(width: visible.width * 0.9, height: visible.width * 0.9 / ratio)
        }
        window.setContentSize(size)
        window.center()
    }

    /// The EasyRPG core waits here until the game has written its last
    /// files. A frozen game never finishes that, so the process then ends
    /// after 3 seconds. The other cores do not wait, so a save that their
    /// game writes at this moment is cut short.
    nonisolated private static func end(status: Int32, killsGame: Bool) {
        if killsGame {
            DispatchQueue.global().asyncAfter(deadline: .now() + 3) { _exit(status) }
            if Thread.isMainThread {
                gamecore_killSession()
            } else {
                DispatchQueue.main.sync { gamecore_killSession() }
            }
        }
        fflush(nil)
        _exit(status)
    }

    // MARK: - Engine events

    private func engineTerminated() {
        gameEnded = true
        if gamecore_didEngineExitCleanly() == 0, !reportedError {
            showError(nil)
        } else if !dialogs.hasError {
            NSApp.terminate(nil)
        }
    }

    private func showError(_ message: String?) {
        send(.error(message))
        reportedError = true
        show(.error(message))
    }

    private func showInfo(_ message: String) {
        send(.info(message))
        show(.info(message))
    }

    // MARK: - Dialogs and the More menu

    /// The controller then drives the sheet over the game, and not the
    /// game. A sheet stays on the window while it moves out.
    private var isGameCovered: Bool {
        dialogs.showsMenu || !dialogs.queue.isEmpty || window.attachedSheet != nil
    }

    private func updateGameInput() {
        controllers.suppressInjection = isGameCovered
    }

    /// AppKit blocks the main thread while a sheet moves out. SDL still holds
    /// the presses from that time, and they are not for the game.
    @objc private func sheetEnded() {
        SDLControllers.shared.pumpEvents()
        updateGameInput()
    }

    private func addDialogsHost() {
        window.contentView?.addSubview(
            NSHostingView(
                rootView: PlayerDialogsHost(player: self, gameTitle: launch.title, dialogs: dialogs)))
    }

    /// A core that fails before it shows its game leaves this app's
    /// window hidden, and a sheet on a hidden window does not show. macOS
    /// also leaves Empo in front of an app that has no window yet.
    private func showWindow() {
        if window.isMiniaturized { window.deminiaturize(nil) }
        if !window.isVisible {
            window.makeKeyAndOrderFront(nil)
            NSApp.activate()
        }
    }

    private func show(_ kind: PlayerDialog.Kind) {
        showWindow()
        dialogs.queue.append(PlayerDialog(kind: kind))
        dialogs.showsMenu = false
    }

    func dialogClosed() {
        switch dialogs.queue.removeFirst().kind {
        case .error:
            gamecore_signalErrorDismissed()
            if gameEnded, !dialogs.hasError { NSApp.terminate(nil) }
        case .info: gamecore_signalInfoDismissed()
        case .quit: NSApp.reply(toApplicationShouldTerminate: quits)
        }
    }

    func quitConfirmed() {
        quits = true
    }

    private func showMenu() {
        guard dialogs.queue.isEmpty else { return }
        showWindow()
        ControllerFocus.shared.activate()
        dialogs.showsMenu = true
    }

    var isFullScreen: Bool { window.styleMask.contains(.fullScreen) }

    /// AppKit ignores the call while a sheet is on the window, and the More
    /// menu runs its items a moment before its sheet is gone.
    func toggleFullScreen() {
        Task {
            if window.attachedSheet != nil {
                let ends = NotificationCenter.default.notifications(
                    named: NSWindow.didEndSheetNotification, object: window)
                for await _ in ends { break }
            }
            window.toggleFullScreen(nil)
        }
    }

    // MARK: - Pause and fast forward

    /// A resume by the user clears every reason, as the menu shows one
    /// paused state.
    @objc func togglePause(_ sender: Any?) {
        setPauseReasons(isPaused ? [] : [.user])
    }

    private func setPauseReasons(_ reasons: Set<PlayerDialogs.PauseReason>) {
        guard !gameEnded else { return }
        let wasPaused = isPaused
        dialogs.pauseReasons = reasons
        controllers.pressesGameKeys = !isPaused
        guard isPaused != wasPaused else { return }
        let paused = isPaused
        if paused {
            controllers.releaseAllHeldInputs()
            gamecore_requestPause()
        } else {
            gamecore_requestResume()
        }
        pausedOverlay.isHidden = !paused
        send(paused ? .paused : .resumed)
    }

    private nonisolated func send(_ message: PlayerMessage) {
        guard let line = try? JSONEncoder().encode(message) else { return }
        messages.withLock { try? $0.write(contentsOf: line + Data("\n".utf8)) }
    }

    @objc func toggleFastForward(_ sender: Any?) {
        actions.runtime.setFastForward(active: !actions.runtime.fastForwardActive)
    }

    @objc func showCheats(_ sender: Any?) {
        actions.handle(EmpoActionCatalog.toggleCheats, pressed: true)
    }

    /// Only Pause and the More menu work while the game is paused. A
    /// release always goes through, so a held button cannot stick.
    private func handleAction(_ action: String, pressed: Bool) -> Bool {
        let worksPaused = [EmpoActionCatalog.pauseMenu, EmpoActionCatalog.moreMenu].contains(action)
        guard !gameEnded, !(pressed && isPaused && !worksPaused) else { return false }
        return actions.handle(action, pressed: pressed)
    }

    func validateMenuItem(_ item: NSMenuItem) -> Bool {
        switch item.action {
        case #selector(togglePause(_:)):
            item.title = isPaused ? String(localized: "Resume") : String(localized: "Pause")
            return !gameEnded
        case #selector(toggleFastForward(_:)):
            item.state = actions.runtime.fastForwardActive ? .on : .off
            return !gameEnded && !isPaused
        case #selector(showCheats(_:)):
            return !gameEnded && !isPaused
        default:
            return true
        }
    }

    @objc private func windowDidMiniaturize(_ notification: Notification) {
        setPauseReasons(dialogs.pauseReasons.union([.minimized]))
    }
    @objc private func windowDidDeminiaturize(_ notification: Notification) {
        setPauseReasons(dialogs.pauseReasons.subtracting([.minimized]))
    }

    // The core does not draw during the full-screen animation, so its last
    // frame fills the new size. That frame has the black bars on the way out,
    // and the window has none, so the bars are cut off.
    @objc private func windowWillEnterFullScreen(_ notification: Notification) {
        setGameGravity(.resizeAspect)
    }
    @objc private func windowWillExitFullScreen(_ notification: Notification) {
        setGameGravity(.resizeAspectFill)
    }

    private func setGameGravity(_ gravity: CALayerContentsGravity) {
        guard launch.fixedAspectRatio else { return }
        for case let layer as CAMetalLayer in window.contentView?.subviews.map(\.layer) ?? [] {
            layer.contentsGravity = gravity
        }
    }

    // macOS 27: when the pointer is over the title bar as a window leaves
    // full screen, the system stops sending key presses to the window,
    // but AppKit still reports it as the key window. A plain AppKit window
    // does the same. Taking the key status again makes the keys come back.
    // AppKit still sees the window as key, so makeKey posts no "did become
    // key" to match the "did resign key", and SFML (PSDK) ignores every key
    // after a lost focus with no gained focus. A call to becomeKey posts it,
    // but the keys then stay lost, so the notification goes out directly.
    @objc private func windowDidExitFullScreen(_ notification: Notification) {
        window.resignKey()
        window.makeKey()
        NotificationCenter.default.post(name: NSWindow.didBecomeKeyNotification, object: window)
    }
    func applicationDidHide(_ notification: Notification) {
        setPauseReasons(dialogs.pauseReasons.union([.hidden]))
    }
    func applicationDidUnhide(_ notification: Notification) {
        setPauseReasons(dialogs.pauseReasons.subtracting([.hidden]))
    }
    func applicationDidResignActive(_ notification: Notification) { controllers.releaseAndForgetHeldInputs() }

    // MARK: - Quit

    private var asksToQuit: Bool { dialogs.queue.contains { $0.kind == .quit } }

    @objc func closeGame(_ sender: Any?) {
        // The run loop keeps the block below until the open question has its
        // answer, and would then ask again.
        guard !asksToQuit else { return }
        // The quit question blocks what calls it until the answer: the main
        // queue, or the timer that reads the controller.
        RunLoop.main.perform { NSApp.terminate(nil) }
    }

    @objc func showAboutEmpo(_ sender: Any?) {
        let empo = Bundle.main.bundleURL.deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent()
        NSApp.orderFrontStandardAboutPanel(options: [
            .applicationName: "Empo",
            .applicationIcon: NSWorkspace.shared.icon(forFile: empo.path),
        ])
    }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        if gameEnded { return .terminateNow }
        guard !asksToQuit else { return .terminateCancel }
        show(.quit)
        return .terminateLater
    }

    // The quit comes from inside the core's frame, which still holds the
    // main thread, and exit() then runs the core's C++ static destructors
    // under it. PSDK's fonts free their textures after SFML's GL context
    // is gone, and the process crashes.
    func applicationWillTerminate(_ notification: Notification) {
        Self.end(status: 0, killsGame: launch.canKillSession)
    }
}

final class PausedOverlay: NSView {
    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        layer?.backgroundColor = NSColor.black.withAlphaComponent(0.55).cgColor
        let label = NSTextField(labelWithString: String(localized: "Paused"))
        label.font = .systemFont(
            ofSize: NSFont.preferredFont(forTextStyle: .largeTitle).pointSize, weight: .semibold)
        label.textColor = .white
        label.translatesAutoresizingMaskIntoConstraints = false
        addSubview(label)
        NSLayoutConstraint.activate([
            label.centerXAnchor.constraint(equalTo: centerXAnchor),
            label.centerYAnchor.constraint(equalTo: centerYAnchor),
        ])
    }

    convenience init() { self.init(frame: .zero) }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }
}
