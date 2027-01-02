---
title: Multi-session
description: Where a game runs, and how a game process lets any game follow any other.
---

## Status

A game runs in one of two places, which `GameRunner` names:

- `app`: the app opens the core with `dlopen` and starts the engine on its main thread. The EasyRPG core then runs its game on a thread of its own. This is the default.
- `gameProcess`: the app starts the `GameProcess` extension (ExtensionKit, iOS 26), and the extension opens one core and plays one game.

The MV and MZ core and the EasyRPG core always run in the app. They can end a game there with `gamecore_killSession`, so any game can follow it. The Ruby cores (RPG Maker XP, VX and VX Ace, and PSDK) and the Ren'Py cores run in a game process only when the person turns on "Quit and switch games" in the Experimental section of Settings. The section shows only when `AppSettings.gameProcessIsInBuild`: the build has one of these cores, an app group, and the extension. Before iOS 26 the toggle is off and says why, because `AppSettings.gameProcessIsAvailable` also needs iOS 26.

The release IPA does not have the extension. SideStore and AltStore give an extension in `Extensions/` no new bundle ID, and iOS then refuses to install the whole app. Feather and zsign give it a new bundle ID, but they do not change `EXExtensionPointIdentifier` or the key in `Extensions/Empo.appexpt`, so the monitor finds no extension. A build from Xcode has the extension. The app reads the setting once at launch (`AppSettings.rubyGameRunnerThisLaunch`), because a core that the app opened stays in the app until the app ends.

In a game process, the app sends `quit` to end a game, and the extension calls `_exit(0)`. The next game gets a new process, so no Ruby VM, class, or SFML state stays behind. Any game can start next, on any core:

- A paused game gives its place to the next game that the user taps. The library asks first, because the paused game loses its progress that is not saved.
- A game that ends shows a "Back to Library" button.
- The More sheet shows "Quit" under "Pause". Quit asks first, then ends the process and goes back to the library.
- The loading screen shows "Stop Loading".

A game of one of these two cores gets the same four in the app.

A Ruby or Ren'Py game that runs in the app cannot end. The screens tell the person to close Empo from the app switcher and open it again.

`EngineSessionCoordinator.openCore` picks the runner and calls `EmpoCoreUseGameProcess`. Every `gamecore_*` call of the app goes through `AppCoreForwarders.c`. In a game process, a forwarder calls the `gameprocess_*` function of the same name in `GameProcessClient.m`, which sends an XPC message to `GameProcessService.m` in the extension. The getters answer from the last status that the extension sent. In the app, a forwarder calls the core that the app opened. `tools/gamecore/generate.ts` writes the list of the forwarded functions, `GameCoreFunctions.h`, and the XPC messages of the relayed functions from `cores/GameCore.h`.

`GameProcessHost.swift` starts and ends the extension. It shows the game in an `EXHostViewController` behind the app's views. The app waits until the old process ended, with a limit of 2 seconds, before it starts a new one. When the extension stops without a `quit`, the app shows the game as stopped. A paused game that loses its process closes.

The app returns to the foreground before the game process does, and iOS throws away what a process draws in the background. So `GameProcessService.m` holds a resume until the game process is in the foreground too.

## On the Mac

The Mac app does not use `GameRunner`. Every game runs in its own process, also an RPG Maker or PSDK game. `GameLauncher` starts the helper app `Empo Player` (`src-player`) with `Process`, one process for each game. The helper is in `Empo.app/Contents/Helpers`. Two or more games can run at the same time, each in its own window.

- `GameLauncher` gives the helper the game, the core, and the settings as JSON after the `--launch` argument (`PlayerLaunch`). The helper opens the core with `dlopen` and runs the game.
- The helper has the sandbox and inherit entitlements. It runs in the sandbox and the container of the Mac app, so the saves are in the same folder as the saves of the library.
- The helper also has the `disable-library-validation` entitlement. The app has an ad hoc signature, which has no Team ID, and without this entitlement the hardened runtime refuses to open a core.
- `Empo --check-cores` starts the helper once for each core in the app, and the helper only opens the core. `scripts/package-mac.sh` runs it on the built app, so a release or a pull request in which a core does not open fails.
- The helper writes `paused` and `resumed` to its stdout. `GameLauncher` stops and starts the play time with these lines. The engine writes its own output to stderr.
- The helper ends with the Mac app. It watches the parent process, and ends the game when the parent ends, also after a crash or a force quit.
- An exit status of 64 (bad launch data) or 70 (the core did not open), or a crash, makes the library show a dialog. A normal quit ends with 0, or with 143 when the Mac app sent `SIGTERM`.
- When the person quits the Mac app with games open, the app asks first. The "Don't ask again" box turns the question off, and "Ask before closing games" in Settings turns it on again.

## Where the data lives

A game process can open only its own folder and the app group folder. It cannot open the app's Documents. The app group ID is `group.` plus the bundle ID of the app. `project.yml` sets it in `EMPO_APP_GROUP`. The app reads it from `NSExtensionFileProviderDocumentGroup` in the `Info.plist` of the `FilesProvider` extension.

`DataDirectory.documentsRootURL` is the folder that holds `Games`, `Data`, `Fonts`, `Profiles` and the rescue folders. It is Documents until the player turns on "Quit and switch games". At the next launch, the app moves each item of Documents into `File Provider Storage` in the app group. Each move moves all items or none. When one item cannot move, the app undoes the other steps, keeps Documents as the root, and tries again at the next launch. Else a game could move without its saves, and a new save in the app group would make the old save a displaced copy. When the app group already has data and Documents has newer saves, the app also does not show the older saves from the app group. Until the move works, Settings shows a warning under "Quit and switch games" when the setting is on, not the note that asks the player to open the app again. The data never moves back. When that folder has an item whose name does not start with `.`, the app uses it as the root, also after the player turns the setting off. The app then runs the games in the app from that folder. When an item in Documents is a link into the app group, the app moves the item that the link points to, then removes the link. When both folders have a folder with the same name, the app merges the two. When both have a file with the same name, the newer file keeps the name, and the older file moves next to it as `<name>.empo-displaced.bak`, the name that `LegacyDataDrain` gives a displaced copy. The `.bak` end keeps the copy out of the save lists of the games.

AltStore and SideStore add `.` and the team ID to the group name when they sign the app. They also write the new name into `NSExtensionFileProviderDocumentGroup`, so the app and the Files app use the same group. The App Store and Xcode do not change the name. The app keeps the group name in UserDefaults (`dataAppGroup`). When a later install removes the extensions but keeps the group entitlement, the app still finds the group and the data in it. The Files app then does not show that data. When the first install has no `FilesProvider`, the app finds no group, and the root is Documents. LiveContainer gives the app a made-up folder for each group name, so the app does not use a group when the `LC_HOME_PATH` environment variable is set. When no app group is available, the root is Documents, the game process is not available, and the Files app shows the data under "On My iPhone", not in the Empo location. If the data was already in the app group, the app does not see it until the group is available again. Settings then does not show the Experimental section.

The `FilesProvider` extension shows the root in the Files app, under Locations. It is an `NSFileProviderExtension`, and `NSExtensionFileProviderDocumentGroup` names the app group. `UIFileSharingEnabled` is on for the root in Documents. Until the data moves, the Empo location in the Files app is empty. After the move, the Files app does not show an empty Documents. Files that other apps send to Empo stay in `Documents/Inbox`, and they make the folder show. A deleted item goes to `.Trash/<UUID>/` in the root, and the Files app shows it in Recently Deleted. The extension removes trashed items after 30 days.

`CABundleStore` keeps its downloaded certificates in the app group, because the game process reads them.

## Reports

A game process session writes a session log only when the debug logs setting is on, like a session in the app. The extension sends its stdout and stderr to the log, and writes a backtrace to it on a crash signal. The app adds lines that start with `[empo]` for what it saw, for example a quit or a process that went away (`SessionLogger.note`).

`GameReport` turns a session log into a text file to share. The file starts with the app version, the commit, the device and the game. The log names the core and the runner. The person can share the newest report of a game from "Share report" in its Info sheet. "Share report" on the error dialog and "Share Report" on the screen of a game that stopped share the report of the last session (`GameReport.last`), which the app keeps across launches.

The debug overlay shows where the game runs. In a game process, it shows the memory of the game process and of the app on separate lines.

## Why this is hard

An iOS app cannot stop itself and start again. Android players such as JoiPlay stop the process after each game with `Process.killProcess()`. On iOS, the app must clean the state of the Ruby VM between games:

- Game A defines `class Foo < Bar`. The class stays in the constant table of the VM.
- Game B runs in the same VM and defines `class Foo < Baz`. Ruby raises `TypeError: superclass mismatch for class Foo`.
- Two games can leave any set of classes, patches, aliases and disposed RGSS objects behind. Nobody can know that set in advance.

A cleanup between sessions worked for some pairs of games with the same Ruby version. It failed on larger sets of games, and on games with different Ruby versions.

A flow that fails at random is worse than a restart. A process for each game makes the cleanup unnecessary. ExtensionKit lets an iOS app start a process of its own, and the app can end that process without ending itself.

## What happens when a game ends

When Ruby raises `SystemExit` or `Reset` in the RPG Maker XP, VX and VX Ace core:

1. `binding-mri.cpp` catches the exception and calls `mkxp_setEngineExitedCleanly()`.
2. `EngineHost::runSession` in `main.cpp` waits for `rqTermAck` (`waitForRGSSAck`), then stops the event thread and clears the framebuffer.
3. `mkxp_setEngineTerminated()` calls the iOS callback.
4. The `AppState` callback sets `phase` to `.ended`. `GameLoadingView` takes the place of the game and says that the game closed. For an error, it says that the game stopped.
5. When the game can end, the screen shows "Back to Library", which ends the game. A Ruby game that runs in the app cannot end, so the screen tells the person to close Empo from the app switcher.
6. On the next launch, `CrashTracker.consumeRecovery()` deletes the `.session-active` markers on disk. Without this step, each launch would say that the last game did not exit cleanly.

The app sets the callback with `gamecore_setEngineTerminatedCallback`, which goes to the core of the game. The other cores call it too. A game that ends before its first frame gets the same screen. For an error, the screen says that the game did not start.

## Scripts that try to quit the process

Two parts of `scripts/preload/platform_compat.rb` in the engine keep a quit inside this flow:

- **`Kernel.exit!` and `Process.exit!` call `Kernel.exit`.** Pokemon Essentials' `pbExit` and many forks call `exit!`. On iOS, `exit!` calls C `_exit(status)`, and the game process ends before the engine can show the end screen. `exit` raises `SystemExit`, and the engine catches it. App Store guideline 2.5.1 also forbids an app that stops its own process.
- **`Thread.critical` and `Thread.critical=` do nothing on Ruby 1.9 and later.** Old RGSS code puts `Marshal.load` and save file I/O in `Thread.critical = true` blocks. Ruby 1.9 removed both methods. Without this part, the game raises `NoMethodError` while it quits, and `SharedState::finiInstance()` crashes while it stops the graphics.

See [`multi-ruby.md`](multi-ruby.md) for the Ruby versions.
