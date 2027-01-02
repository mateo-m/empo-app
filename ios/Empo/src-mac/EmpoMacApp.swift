// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Mateo M. Additional terms apply: see ADDITIONAL-TERMS.md.

import AppKit
import SwiftUI

@main
struct EmpoMacApp: App {
    @NSApplicationDelegateAdaptor private var delegate: EmpoMacAppDelegate
    @State private var settings = AppSettings.shared

    init() {
        if CommandLine.arguments.contains(GameLauncher.checkCoresArgument) {
            exit(GameLauncher.checkCores() ? 0 : 1)
        }
        ErrorReports.apply(enabled: AppSettings.shared.errorReports)
    }

    var body: some Scene {
        Window(AppInfo.name, id: "library") {
            LibraryWindow()
                .controllerFocusScope()
                .frame(minWidth: 720, minHeight: 480)
                .environment(\.appSettings, settings)
                .environment(\.gameLibrary, GameLibrary.shared)
        }
        .defaultSize(width: 1080, height: 720)
        .commands {
            AboutCommand()
            LibraryCommands()
            InspectorCommands()
            HelpCommands()
        }

        WindowGroup("Game Settings", id: GameSettingsWindow.id, for: String.self) { $gameID in
            if let gameID {
                PresentedScope(content: GameSettingsWindow(gameID: gameID))
                    .environment(\.appSettings, settings)
                    .windowNotRestored()
            }
        }
        .defaultSize(width: 520, height: 640)
        .windowResizability(.contentMinSize)

        Window("Game Cores", id: HelpCommands.gameCoresWindowID) {
            PresentedScope(content: NavigationStack { GameCoresView() })
                .frame(minWidth: 420, minHeight: 360)
                .tint(.brand)
                .windowNotRestored()
        }
        .defaultSize(width: 520, height: 560)

        Window("Open-Source Licenses", id: HelpCommands.licensesWindowID) {
            PresentedScope(content: NavigationStack { LicensesView() })
                .frame(minWidth: 420, minHeight: 360)
                .tint(.brand)
                .windowNotRestored()
        }
        .defaultSize(width: 560, height: 640)

        Settings {
            PresentedScope(content: MacSettingsView())
                .environment(\.appSettings, settings)
        }
    }
}

private struct AboutCommand: Commands {
    var body: some Commands {
        CommandGroup(replacing: .appInfo) {
            Button("About \(AppInfo.name)") {
                NSApp.orderFrontStandardAboutPanel(options: [.credits: credits])
            }
            if UpdateChecker.isSideloadBuild {
                CheckForUpdatesButton()
            }
        }
    }

    private var credits: NSAttributedString {
        let text = NSMutableAttributedString(
            string: String(localized: "Made with ☕ by Mateo M."),
            attributes: [
                .font: NSFont.systemFont(ofSize: NSFont.smallSystemFontSize),
                .foregroundColor: NSColor.secondaryLabelColor,
                .paragraphStyle: {
                    let style = NSMutableParagraphStyle()
                    style.alignment = .center
                    return style
                }(),
            ]
        )
        let name = (text.string as NSString).range(of: "Mateo M.")
        if name.location != NSNotFound {
            text.addAttribute(.link, value: URL(string: "https://github.com/mateo-m")!, range: name)
        }
        return text
    }
}

struct CheckForUpdatesButton: View {
    var body: some View {
        Button("Check for Updates…") {
            Task { await MacUpdates.shared.checkNow() }
        }
    }
}

struct HelpCommands: Commands {
    static let gameCoresWindowID = "game-cores"
    static let licensesWindowID = "licenses"

    var body: some Commands {
        CommandGroup(replacing: .help) { HelpMenuItems() }
    }
}

struct HelpMenuItems: View {
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        Link("\(AppInfo.name) Support", destination: EmpoLink.support)
        Divider()
        Link("Privacy Policy", destination: EmpoLink.privacy)
        Link("Terms of Use", destination: EmpoLink.terms)
        Link("Source Code on GitHub", destination: EmpoLink.sourceCode)
        Divider()
        Button("Game Cores") { openWindow(id: HelpCommands.gameCoresWindowID) }
        Button("Open-Source Licenses") { openWindow(id: HelpCommands.licensesWindowID) }
    }
}

@MainActor
final class EmpoMacAppDelegate: NSObject, NSApplicationDelegate {
    private let controllerFocusInput = SDLControllerFocusInput(focus: .shared)

    func applicationDidFinishLaunching(_ notification: Notification) {
        // Each game reads the newest file when it starts.
        CABundleStore.refreshIfStale {}
        MacUpdates.shared.checkIfStale()
        #if DEBUG
        UITestVirtualController.connectIfRequested()
        // A unit test drives pads in this host app, and their presses must
        // not act on its screens.
        guard ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] == nil else { return }
        #endif
        controllerFocusInput.start()
    }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        GameLauncher.shared.confirmQuit()
    }
}
