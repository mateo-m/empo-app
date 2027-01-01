---
title: Pause and resume
description: The two pause modes, and the frozen-frame snapshots that bridge the game window into SwiftUI transitions.
---

## Overview

The app has two pause modes:

1. **Manual pause.** The user taps the pause button in the toolbar. The engine stops, the UI goes back to the library, and the game card shows a pause indicator. A tap on the card resumes the game with a hero zoom animation. Before iOS 18 the player opens with the standard push.
2. **Background pause.** The app moves to the background. The engine stops with no UI change, and the player view stays mounted. The game resumes when the app comes back to the foreground.

Both modes use the same engine pause. They differ in how the UI responds. The Ruby cores block the game thread on a condition variable. The MV/MZ core stops the game in its web page. The EasyRPG core holds its game thread. On iOS, the Ren'Py cores tell the game that the app went to the background. On a Mac, they hold the game between two frames.

The app calls the `gamecore_*` functions. `AppCoreForwarders.c` sends each call to the core of the game, so the app uses the same flow for every core.

---

## Engine pause in the RPG Maker XP, VX and VX Ace core

### Flow

1. The UI calls `gamecore_requestPause()`. This sets an atomic flag.
2. On the next frame, `GraphicsPrivate::checkPause()` in `graphics.cpp` sees the flag. It captures a snapshot (see below), then calls `mkxp_checkPause()`.
3. `mkxp_checkPause()` pauses all `AL_PLAYING` audio sources, calls the paused callback, and blocks on the condition variable.
4. The engine thread is now frozen. No rendering, no audio, no script execution.
5. The UI calls `gamecore_requestResume()`. This signals the condition variable.
6. `mkxp_checkPause()` unblocks, resumes the paused audio sources, and returns.
7. `checkPause()` resets the frame timing, so the FPS limiter does not try to catch up.

### Audio: the context must stay current

Apple's iOS OpenAL implementation starts audio hardware activity when `alcMakeContextCurrent(ctx)` restores a context. Source state, suspend calls, and listener gain do not change this. The result is an audible blip on resume.

So the engine **never touches the OpenAL context**. No `alcMakeContextCurrent(NULL)`, no `alcMakeContextCurrent(ctx)`. The context stays current the entire time. The engine pauses and resumes individual sources:

- **On pause:** call `alSourcePause()` on each `AL_PLAYING` source, tracked by ID.
- **On resume:** call `alSourcePlay()` on the tracked sources. Audio continues where it stopped.

---

## Engine pause in the PSDK cores

`psdk_app_bridge.cpp` holds the same flow:

1. `psdk_requestPause()` sets an atomic flag.
2. The core calls the frame callback one line before it swaps the buffers. When the flag is set, `captureSnapshot()` reads the game picture from the default framebuffer.
3. `psdk_pause_audio` stops all game sound. SFMLAudio keeps no list of its sources, so the core pauses the whole OpenAL Soft device.
4. It calls the paused callback and waits on the condition variable.
5. `psdk_requestResume()` clears the flag, signals the condition variable, and clears the snapshot. `psdk_resume_audio` starts the sound again.

## Pause in the RPG Maker MV and MZ core

The game runs in a `WKWebView`, so there is no engine thread to block. `mvmz_app_bridge.m` asks the core to stop the game, and the core's `runtime.js` stops it in the page:

1. `mvmz_requestPause()` calls `mvmz_pause`, which calls `__mvmz.pause()` in the page.
2. `runtime.js` keeps the `requestAnimationFrame` callbacks and does not run them. It suspends the Web Audio context and pauses each playing `<video>` and `<audio>` element.
3. When the call returns, `WKWebView takeSnapshotWithConfiguration:` captures the frame the game stopped on. The paused callback fires with that snapshot.
4. `mvmz_requestResume()` calls `mvmz_resume`, which calls `__mvmz.resume()`. It runs the kept callbacks on the next frame, resumes the audio and the media, and sets `SceneManager._currentTime` to now. Without this, MV runs up to 15 updates at once to catch up with the pause.

## Pause in the RPG Maker 2000 and 2003 core

1. `gamecore_requestPause()` calls `easyrpg_pause`, which returns the number of the request.
2. At its next frame, the core stops the sound output and calls the paused callback on the game thread, with that number. The thread then waits.
3. The bridge goes to the main thread and drops a report whose number is not the one of the last request, because the user can resume and pause again before the report arrives. Else it copies the newest picture of the game as the snapshot, and fires the paused callback of the app.
4. `gamecore_requestResume()` calls `easyrpg_resume`, which wakes the thread and starts the sound output. The core reports the next picture as the rendered frame.

## Pause in the Ren'Py cores

On iOS, Ren'Py has its own pause for an app that goes to the background, so `renpy_app_bridge.m` uses it for both modes. SDL does not see the real background and foreground: SDL 2 reads them in an app delegate that Empo does not use, and the bridge turns off the observer of SDL 3. Without that, a game that the person paused would start again when the app comes back.

1. `gamecore_requestPause()` sets a flag and asks Ren'Py to draw. Ren'Py draws a frame only when the picture changes.
2. SDL calls `swapBuffers` at the end of the frame. The bridge replaced that method. It reads the picture into the snapshot, and sends SDL's two background events.
3. Ren'Py stops its sound and saves the place in the game. Then `main.py` tells the bridge, which calls the paused callback. The app can end the game process in that callback, so the save must come first. Ren'Py waits for the foreground event.
4. `gamecore_requestResume()` sends SDL's two foreground events. The bridge calls the resumed callback after the next frame.

On a Mac, Ren'Py has no such pause. `swapBuffers` stops the sound and calls the paused callback, then runs the app's events itself until the resume. SDL sees none of these events, so the menus and the quit sheet work and no key reaches the game. Ren'Py saves nothing at a pause there.

## Sound after a call

A call stops the sound output of the process. iOS does not start it again, and OpenAL Soft does not start it either. `AudioSession.m` runs in the process that holds the core, and it starts the sound again:

1. An interruption that begins, a move to the background, or headphones or a screen with speakers that go away mark the sound as stopped. iOS can send the start of an interruption with no end. A suspended process can get no notification at all.
2. When the interruption ends, or when the scene becomes active, it turns the audio session on again. If iOS refuses, the next activation tries again.
3. It calls `gamecore_restartAudio()` only while the scene is active. A sound device that starts in the background fails, because the app has no background audio mode.
4. The Ruby cores pause and resume the OpenAL Soft device, which starts its output again. If the start fails, OpenAL Soft marks the device disconnected, and the core reopens it. A paused game keeps its sources or its device paused until its resume. The MV/MZ core does nothing, because WebKit plays its sound. The EasyRPG core pauses and starts its audio queue again. The Ren'Py cores tell SDL about an interruption and its end, because SDL starts its sound again only after one that it saw.

The picture of a movie in a Ren'Py game does not stop with the sound. So the bridge pauses Ren'Py's sound when an interruption begins, which also holds the movie, and `gamecore_restartAudio()` ends that pause. `main.py` keeps this pause apart from the pause of the game, so the end of a call does not start the sound of a paused game.

---

## Snapshot: a still copy for SwiftUI transitions

### The problem

The game window is a fullscreen `UIWindow` behind the SwiftUI layer. The app cannot move it, resize it, or include it in SwiftUI view transitions. When the hero zoom animation goes from a game card into the player, there is nothing at the destination. The game window is not part of the SwiftUI view hierarchy, and `PlayerView` is a transparent controls overlay.

### The pattern

Capture the last frame. Animate the still image. Show the live game when the animation ends. Apple uses the same technique for the app switcher and rotation transitions, and gives it to apps as `UIView.snapshotView(afterScreenUpdates:)`.

### Implementation

**Capture in the RPG Maker XP, VX and VX Ace core (`graphics.cpp`):**

Before the engine blocks, `GraphicsPrivate::checkPause()` reads `lastPresentedFrame` with `glReadPixels` and stores it with `mkxp_setSnapshot()`. On the first frame of a session, it reads the front buffer.

It reads the last presented frame, not the frame it just drew. A scene change can run Ruby for a long time with no frame. The first frame after that belongs to the new scene, and an empty scene is black.

It never reads FBO 0, the screen. After `swapBuffers`, iOS leaves the on-screen framebuffer with undefined content. The engine's 2D projection maps Y from top to bottom, so the pixel data is already in the correct orientation.

**Storage (`app_bridge.cpp`, `psdk_app_bridge.cpp`):**

Each of these two cores copies the RGBA data into a `std::vector<unsigned char>`, and a mutex guards the vector. The MV/MZ and EasyRPG bridges use an `NSMutableData` instead. The app reads it with two calls: `gamecore_getSnapshotSize()` gives the dimensions, and `gamecore_copySnapshotRGBA()` copies the bytes into a buffer that the app owns.

**Retrieval (Swift, `EngineSessionCoordinator.swift`):**

The paused callback runs on the engine thread, or on the main thread with the MV/MZ and EasyRPG cores. `capturePauseSnapshot()` reads the snapshot and converts the bytes to a `CGImage`, then to a `UIImage`. The callback then goes to the main thread. `AppState.handlePause(snapshot:)` stores the image as `pauseManager.pauseSnapshot`. It ignores a background pause.

**Display (Swift, `PauseSnapshotOverlay.swift`):**

`GameLoadingView` and `PlayerView` both show the snapshot with `PauseSnapshotOverlay` at `engineState.gameRect`. This is the exact viewport position that the engine uses, with the portrait layout and safe areas included.

**Cleanup (Swift, `PlayerView`):**

When `PlayerView` appears, it copies `pauseManager.pauseSnapshot` into a local `@State`. It starts the fade when `pauseManager.snapshotCanFade` becomes true. The fade uses `Motion.standard`. When the fade completes, the view clears the local copy, `pauseManager.pauseSnapshot`, and `snapshotCanFade`. The live game is now visible under it.

### Portrait layout

In portrait mode, the game renders at the top of the screen, with the touch controls below. Put the snapshot at `engineState.gameRect` to match this layout. Do not stretch it to fill the screen. `gameRect` is in logical points and already includes the safe area insets, the aspect ratio, and the vertical alignment settings.

---

## Resume animation timing

The resume transition has two stages. Both show the same snapshot, so the picture does not jump.

### Stage 1: hero zoom (`GameLoadingView`)

The hero zoom from the game card to `GameLoadingView` needs a visible library. So `resumePausedGame()` does not change the phase at once:

1. `handleGameTap` calls `appState.resumePausedGame()`, then pushes the game.
2. `resumePausedGame()` clears `pausedGame`, sets `snapshotCanFade` to false, and calls `gamecore_requestResume()`. The engine unblocks. The phase does not change yet.
3. The push shows `GameLoadingView` with the hero zoom. The destination shows the snapshot at `engineState.gameRect` on a black background.

### Stage 2: handoff to `PlayerView`

1. After 350 ms, the hero zoom duration, `resumePausedGame()` sets `phase = .playing`.
2. The library hides, and `PlayerView` appears. `PlayerView` shows the same snapshot at `engineState.gameRect`. The controls stay hidden until the fade starts.
3. When the engine draws its first frame, `coordinatorFrameRendered()` sets `snapshotCanFade` to true. That frame can come during the hero zoom, and then the fade starts as soon as `PlayerView` appears. If no frame comes in 300 ms after the zoom, a backup timer in `resumePausedGame()` sets it.
4. The snapshot fades out, and the controls fade in. The live game shows under the snapshot.

---

## Key files

| File                                           | Role                                                                          |
| ---------------------------------------------- | ----------------------------------------------------------------------------- |
| `mkxp-z-apple-mobile/src/display/graphics.cpp` | `GraphicsPrivate::checkPause()`: snapshot capture in the RPG Maker XP, VX and VX Ace core        |
| `mkxp-z-apple-mobile/src/app_bridge.cpp`       | Condition variable, audio pause and resume, snapshot storage                  |
| `cores/psdk/psdk_app_bridge.cpp`    | The same pause, audio, and snapshot code for the PSDK cores                   |
| `cores/mvmz/mvmz_app_bridge.m`              | Pause, resume, and snapshot for the MV/MZ core                                |
| `cores/easyrpg/easyrpg_app_bridge.m`           | Pause, resume, and snapshot for the EasyRPG core                              |
| `cores/renpy/renpy_app_bridge.m`               | Pause, resume, and snapshot for the Ren'Py cores                              |
| `mvmz-apple-mobile/src/runtime.js`             | Keeps the frames and pauses the audio in the page                             |
| `ios/Empo/src/App/AppCoreForwarders.c`         | Sends each `gamecore_*` call to the core of the game                          |
| `ios/Empo/GameProcess/AudioSession.m`          | Audio session category, and the sound restart after a call                    |
| `ios/Empo/src/App/PauseManager.swift`          | `pausedGame`, `pauseSnapshot`, `snapshotCanFade`                              |
| `ios/Empo/src/App/AppState.swift`              | `requestPause()`, `handlePause(snapshot:)`, `resumePausedGame()`             |
| `ios/Empo/src/App/EngineSessionCoordinator.swift` | Paused callback, `capturePauseSnapshot()`, frame-rendered callback         |
| `ios/Empo/src/App/EngineState.swift`           | Background pause and resume (`requestBackgroundPause()`, `resumeFromBackground()`) |
| `ios/Empo/src/Design/PauseSnapshotOverlay.swift` | Shows the snapshot at `engineState.gameRect`                                |
| `ios/Empo/src/Library/GameLoadingView.swift`   | Snapshot during the hero zoom (stage 1)                                       |
| `ios/Empo/src/Library/GameLibraryView.swift`   | `handleGameTap()`: the start of the resume flow                               |
| `ios/Empo/src/Player/PlayerView.swift`         | Snapshot fade-out with the controls (stage 2), pause button                   |
| `ios/Empo/src/App/RootView.swift`              | Library or player by phase, background pause triggers                         |
