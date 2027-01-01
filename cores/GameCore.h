// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Mateo M. Additional terms apply: see ADDITIONAL-TERMS.md.

// GameCore.h - the interface a launcher calls a game core through.
//
// Every core implements each function here under this exact name, in
// its own bridge: cores/<core>/<core>_app_bridge.*. The bridge includes
// this file, so the compiler checks every signature. Each core links
// with cores/gamecore.exports, so the linker fails when a bridge leaves
// a function out, and the core exports nothing else.
//
// tools/gamecore/generate.ts reads this file and writes the export list,
// the forwarders of the launchers, and the game process relay. Run it
// after each change here. CI fails when its output differs from git.
//
// The launcher links no core. It opens the core of the game that the
// person picked with dlopen, and calls these names in that image.
//
// A launcher starts a game with these calls, in this order:
// gamecore_setDebugLogPath, gamecore_setSetting for each setting,
// gamecore_applySessionConfig, gamecore_resetSessionState,
// gamecore_setGamePath, then gamecore_run_app. Empo makes them in
// ios/Empo/src/App/GameCoreLaunch.swift.

#ifndef GAME_CORE_H
#define GAME_CORE_H

#include <stdbool.h>

// Key codes. Each value is the USB HID usage ID of the key on the
// keyboard page (0x07).

enum {
    GAMECORE_SCANCODE_UNKNOWN = 0,

    GAMECORE_SCANCODE_A = 4,
    GAMECORE_SCANCODE_B = 5,
    GAMECORE_SCANCODE_C = 6,
    GAMECORE_SCANCODE_D = 7,
    GAMECORE_SCANCODE_E = 8,
    GAMECORE_SCANCODE_F = 9,
    GAMECORE_SCANCODE_G = 10,
    GAMECORE_SCANCODE_H = 11,
    GAMECORE_SCANCODE_I = 12,
    GAMECORE_SCANCODE_J = 13,
    GAMECORE_SCANCODE_K = 14,
    GAMECORE_SCANCODE_L = 15,
    GAMECORE_SCANCODE_M = 16,
    GAMECORE_SCANCODE_N = 17,
    GAMECORE_SCANCODE_O = 18,
    GAMECORE_SCANCODE_P = 19,
    GAMECORE_SCANCODE_Q = 20,
    GAMECORE_SCANCODE_R = 21,
    GAMECORE_SCANCODE_S = 22,
    GAMECORE_SCANCODE_T = 23,
    GAMECORE_SCANCODE_U = 24,
    GAMECORE_SCANCODE_V = 25,
    GAMECORE_SCANCODE_W = 26,
    GAMECORE_SCANCODE_X = 27,
    GAMECORE_SCANCODE_Y = 28,
    GAMECORE_SCANCODE_Z = 29,

    GAMECORE_SCANCODE_1 = 30,
    GAMECORE_SCANCODE_2 = 31,
    GAMECORE_SCANCODE_3 = 32,
    GAMECORE_SCANCODE_4 = 33,
    GAMECORE_SCANCODE_5 = 34,
    GAMECORE_SCANCODE_6 = 35,
    GAMECORE_SCANCODE_7 = 36,
    GAMECORE_SCANCODE_8 = 37,
    GAMECORE_SCANCODE_9 = 38,
    GAMECORE_SCANCODE_0 = 39,

    GAMECORE_SCANCODE_RETURN = 40,
    GAMECORE_SCANCODE_ESCAPE = 41,
    GAMECORE_SCANCODE_BACKSPACE = 42,
    GAMECORE_SCANCODE_TAB = 43,
    GAMECORE_SCANCODE_SPACE = 44,

    GAMECORE_SCANCODE_MINUS = 45,
    GAMECORE_SCANCODE_EQUALS = 46,
    GAMECORE_SCANCODE_LEFTBRACKET = 47,
    GAMECORE_SCANCODE_RIGHTBRACKET = 48,
    GAMECORE_SCANCODE_BACKSLASH = 49,
    GAMECORE_SCANCODE_SEMICOLON = 51,
    GAMECORE_SCANCODE_APOSTROPHE = 52,
    GAMECORE_SCANCODE_GRAVE = 53,
    GAMECORE_SCANCODE_COMMA = 54,
    GAMECORE_SCANCODE_PERIOD = 55,
    GAMECORE_SCANCODE_SLASH = 56,

    GAMECORE_SCANCODE_F1 = 58,
    GAMECORE_SCANCODE_F2 = 59,
    GAMECORE_SCANCODE_F3 = 60,
    GAMECORE_SCANCODE_F4 = 61,
    GAMECORE_SCANCODE_F5 = 62,
    GAMECORE_SCANCODE_F6 = 63,
    GAMECORE_SCANCODE_F7 = 64,
    GAMECORE_SCANCODE_F8 = 65,
    GAMECORE_SCANCODE_F9 = 66,
    GAMECORE_SCANCODE_F10 = 67,
    GAMECORE_SCANCODE_F11 = 68,
    GAMECORE_SCANCODE_F12 = 69,

    GAMECORE_SCANCODE_RIGHT = 79,
    GAMECORE_SCANCODE_LEFT = 80,
    GAMECORE_SCANCODE_DOWN = 81,
    GAMECORE_SCANCODE_UP = 82,

    GAMECORE_SCANCODE_LCTRL = 224,
    GAMECORE_SCANCODE_LSHIFT = 225,
    GAMECORE_SCANCODE_LALT = 226,

    GAMECORE_SCANCODE_HOME = 74,
};

// Lifecycle callbacks (Engine -> UI). Every callback in this file fires on
// a thread of the core or on the main thread. The UI must dispatch to main
// for any UI updates.
typedef void (*gamecore_EngineTerminatedCallback)(void *userdata);
typedef void (*gamecore_GameRectChangedCallback)(float x, float y, float w, float h, void *userdata);

// Text-input mode callback (Engine -> UI). See the text input section
// below.
typedef void (*gamecore_TextInputModeCallback)(int active, void *userdata);

typedef void (*gamecore_ErrorMessageCallback)(const char *message, void *userdata);
typedef void (*gamecore_InfoMessageCallback)(const char *message, void *userdata);

typedef enum {
    // The game read a save. The detail is the file name.
    GAMECORE_SAVE_LOAD = 0,
    // The engine repaired a broken value in a save that the game writes
    // or reads. The detail is the file name and the fault.
    GAMECORE_SAVE_REPAIRED = 1,
    // The web content process of the game stopped, and the core started
    // the game again at the last point where the game could save. The
    // game state since then is gone. The detail is the log line of the
    // stop.
    GAMECORE_SAVE_RESUMED_AFTER_STOP = 2,
    // The web content process of the game stopped, and the core started
    // the game again at its title screen. The detail is the log line of
    // the stop.
    GAMECORE_SAVE_TITLE_AFTER_STOP = 3,
    // The game called a Windows function that the core has no copy of,
    // once for each function in a session. The detail is
    // "<library>:<function>", such as "amutils:GetSecurityCode".
    GAMECORE_WINDOWS_FUNCTION_MISSING = 4,
} GameCoreSaveEvent;

typedef void (*gamecore_SaveEventCallback)(GameCoreSaveEvent event, const char *detail, void *userdata);

// Fires when paused (snapshot captured, audio suspended).
typedef void (*gamecore_PausedCallback)(void *userdata);
typedef void (*gamecore_ResumedCallback)(void *userdata);

// One-shot: fires after first frame is swapped post-resume
// (or fresh start). UI uses this to fade the snapshot / dismiss loading.
typedef void (*gamecore_FrameRenderedCallback)(void *userdata);

typedef enum {
    GAMECORE_VALIGN_TOP = 0,
    GAMECORE_VALIGN_TOP_CENTER = 1,
    GAMECORE_VALIGN_CENTER = 2,
} GameCoreVerticalAlignment;

typedef struct {
    const char *userDataDirectory;
    const char *sharedFontsDirectory;
    GameCoreVerticalAlignment verticalAlignment;
} GameCoreSessionConfig;

#ifdef __cplusplus
extern "C" {
#endif

// Runs the core on the calling thread, which must be the main thread.
// argv holds argv[0] of the process only, and argc is 1. A core keeps
// argv for the whole game. A core may hold the thread until the
// game ends, or return at once and run the game on its own threads.
//
// Call it from a run loop callout, never from a block on the main
// dispatch queue. A core that holds the thread would stop the queue,
// and a core that dispatch_syncs to it would deadlock.
int gamecore_run_app(int argc, char **argv);

int gamecore_isGameReady(void);

// A parameter named path is a file path, never an empty string. The
// game process relay sends it in the file system form.
void gamecore_setGamePath(const char *path);

int gamecore_isEngineTerminated(void);

// True when the game ended itself, for example from its own "Exit"
// menu item. The UI checks this in its engine-terminated callback to
// skip the "didn't exit cleanly" alert.
int gamecore_didEngineExitCleanly(void);

// True when the game thread did not stop after a stop request. The
// core cannot recover, so the UI tells the person to close the app
// from the app switcher.
int gamecore_isEngineHung(void);

void gamecore_setEngineTerminatedCallback(gamecore_EngineTerminatedCallback cb, void *userdata);
void gamecore_setGameRectChangedCallback(gamecore_GameRectChangedCallback cb, void *userdata);

// scancode: GAMECORE_SCANCODE_* value. pressed: 1=down, 0=up.
void gamecore_injectKeyEvent(int scancode, int pressed);

// The launcher's name and version (UI -> Engine). A core that lets a
// game ask which launcher runs it gives the game these. Set them once
// before the game starts. A NULL or "" name clears the identity. A NULL
// or "" version gives the game "unknown".
void gamecore_setLauncherIdentity(const char *name, const char *version);

// CA certificate bundle (UI -> Engine).
//
// The absolute path to a PEM CA bundle, for example the Mozilla root
// store. A core that makes its own TLS connections checks the server
// certificates with it. A core that uses the system network stack
// ignores it. Set it once before the game starts.
//
// When it is not set, the core's own TLS connections fail, because no
// root can verify a certificate. Plain http still works.
void gamecore_setCABundlePath(const char *path);

// Text input (UI <-> Engine).
//
// The mode callback fires on the main thread when the game starts or
// stops to ask for text. The UI shows or hides the system keyboard.
//
// `gamecore_pushTextInput` sends the typed text to the game as UTF-8,
// in strings of any length.
//
// `gamecore_isTextInputActive()` tells the UI if the game reads text
// now, so the UI sends no text that nobody reads.
void gamecore_setTextInputModeCallback(gamecore_TextInputModeCallback cb, void *userdata);
void gamecore_pushTextInput(const char *utf8);
int gamecore_isTextInputActive(void);

double gamecore_getAverageFPS(void);

// The frame rate that the core aims for. A core that reads the game's
// own rate returns it, often 40 or 60, and 0 when no game runs. A core
// with a fixed rate always returns that rate. The UI compares the
// average FPS with this number to tell "full speed" from "slow".
int gamecore_getTargetFPS(void);

const char *gamecore_getGameTitle(void);

// The insets are in points. Call it on the main thread. The core
// applies the insets at its next layout pass.
void gamecore_setSafeAreaInsets(float top, float bottom, float left, float right);

// The host may confine the game picture to a sub-rectangle of the
// window. x/y/w/h are fractions of the window in [0,1], top-left
// origin. isPortrait tags the orientation the region was computed
// for. The engine draws automatic placement while the window
// orientation does not match (rotation safety). With fixed aspect
// ratio on (the default), the picture aspect-fits centered inside
// the region. With it off, the picture stretches to fill the
// region, mirroring the no-region path. The vertical-alignment
// preset and the safe-area insets apply only on the no-region path.
// The core applies the region at its next layout pass.
void gamecore_setHostViewportRegion(float x, float y, float w, float h, bool isPortrait);

// Back to automatic placement, as if no region was ever set.
void gamecore_clearHostViewportRegion(void);

// The UIWindow* the game draws in, or NULL before the core creates it.
// Owned by the core. Do not retain. For embedding host controls in the
// same window stack as the game view on iOS.
//
// On macOS it is the NSWindow* that the core made for the game, or an
// NSView* that the launcher puts in a window of its own. It is NULL
// until gamecore_run_app made it.
void *gamecore_getGameWindow(void);

GameCoreVerticalAlignment gamecore_getVerticalAlignment(void);

// GameCoreSessionConfig.userDataDirectory is a folder that the launcher
// gives the game for its saves and other files. A core that has no
// place of its own for these files writes them to this folder. A core
// whose game keeps its files in its own folder ignores it. NULL means
// that the launcher gives the game no such folder.
//
// GameCoreSessionConfig.sharedFontsDirectory is a font folder that all
// games share, like the system font folder of a desktop. A core that
// loads fonts from files loads these after the game's own fonts. NULL
// means no shared folder.
void gamecore_applySessionConfig(const GameCoreSessionConfig *config);

// A per-game setting that only some cores know (UI -> Engine). The
// keys are the GAMECORE_SETTING_* names below. An unknown key writes a
// warning to the log and changes nothing. Add a field to
// GameCoreSessionConfig only when every core needs it.
void gamecore_setSetting(const char *key, const char *value);

// "1" or "0". The PSDK, MV/MZ and EasyRPG cores.
#define GAMECORE_SETTING_SMOOTH_SCALING "smoothScaling"
// "1" or "0". The PSDK core.
#define GAMECORE_SETTING_FIXED_ASPECT_RATIO "fixedAspectRatio"
// The file (.sf2 or .dls) that plays MIDI music. "" plays it with the small
// synthesizer of the core. The EasyRPG core reads it at the start of a game.
#define GAMECORE_SETTING_MIDI_SOUND_FONT "midiSoundFont"
// The RTP folders that the player added, with ':' between them. The EasyRPG
// core reads them at the start of a game, before the free RTP that it ships.
#define GAMECORE_SETTING_RTP_FOLDERS "rtpFolders"
// The folder of the private key that signs the saves. The Ren'Py cores.
#define GAMECORE_SETTING_SIGNING_KEY_FOLDER "signingKeyFolder"
// The mkxp core reads the keys below.
//
// A JSON object of mkxp.json keys, which the engine merges over the
// game's own mkxp.json. "" clears it.
#define GAMECORE_SETTING_CONFIG_OVERLAY "configOverlay"
// "18", "19" or "31".
#define GAMECORE_SETTING_RUBY_VERSION "rubyVersion"
// "legacy" or "modern".
#define GAMECORE_SETTING_SYNTAX_TRANSFORM "syntaxTransform"
// "1" or "0" each.
#define GAMECORE_SETTING_POSTLOAD_SCRIPTS "postloadScripts"
#define GAMECORE_SETTING_IN_GAME_KEYBOARD "inGameKeyboard"
#define GAMECORE_SETTING_JOIPLAY_COMPAT "joiplayCompat"
#define GAMECORE_SETTING_NETWORK_ENABLED "networkEnabled"

// Lines about the running engine for the debug overlay, one per line.
// Call it on the main thread. The text stays valid until the next call.
// Empty when the core has nothing to add.
const char *gamecore_getDetails(void);

void gamecore_setShowViewportBounds(bool enabled);

// Cheat menu toggle (UI -> Engine). The change applies while the game
// runs.
void gamecore_setCheatsEnabled(bool enabled);
bool gamecore_getCheatsEnabled(void);

// True lets the core read game controllers with its own key bindings.
// A launcher that reads the controllers itself sets false, so that no
// press arrives twice. The default is true. The change applies at once.
void gamecore_setGameControllerCaptureEnabled(bool enabled);

// True makes a touch act as the mouse for the game. The default is
// false.
void gamecore_setTouchMouseEnabled(bool enabled);

void gamecore_setViewportBoundsColor(float r, float g, float b, float a);

// Error routing (Engine -> UI). The UI shows the message in an alert
// and calls gamecore_signalErrorDismissed when the person closes it. A
// core that waits for that blocks its engine thread until the call. A
// core that does not wait ignores it, and a core with no messages never
// calls the callback.
void gamecore_signalErrorDismissed(void);

void gamecore_setErrorMessageCallback(gamecore_ErrorMessageCallback cb, void *userdata);

// Info-message routing (Engine -> UI). Games show a notice, for example
// a version banner, and then keep running. This is not
// an error: the UI shows a plain alert and calls
// gamecore_signalInfoDismissed when the person closes it. The same
// rules as for errors apply.
void gamecore_signalInfoDismissed(void);

void gamecore_setInfoMessageCallback(gamecore_InfoMessageCallback cb, void *userdata);

// Save events (Engine -> UI). They fire on a core thread or on the main
// thread, and the game does not wait. A core that does not report saves
// or restarts never calls it.
void gamecore_setSaveEventCallback(gamecore_SaveEventCallback cb, void *userdata);

// Pause / Resume (UI <-> Engine).
//   1. UI calls `gamecore_requestPause()`
//   2. At its next frame, the core pauses audio, fires the paused
//      callback, and waits
//   3. UI calls `gamecore_requestResume()` to unblock

void gamecore_requestPause(void);
void gamecore_requestResume(void);

// Starts the game sound again after iOS stopped it for a call. The host
// turns its audio session on again first. A paused game stays silent
// until its resume. The host calls it on the main thread.
void gamecore_restartAudio(void);

// Copy the snapshot into `dest` (must be at least width*height*4 bytes).
// Returns true if a snapshot was available, false if empty.
bool gamecore_copySnapshotRGBA(unsigned char *dest, int destSize, int *width, int *height);

// Returns the snapshot dimensions without copying. Use to pre-allocate
// the buffer for gamecore_copySnapshotRGBA.
bool gamecore_getSnapshotSize(int *width, int *height);

void gamecore_setPausedCallback(gamecore_PausedCallback cb, void *userdata);
void gamecore_setResumedCallback(gamecore_ResumedCallback cb, void *userdata);
void gamecore_setFrameRenderedCallback(gamecore_FrameRenderedCallback cb, void *userdata);

// Fast-forward multiplier. At N > 1 the game runs N times faster. The
// change applies while the game runs. Range: 1 (off) or 2-9 (on).
void gamecore_setFastForwardMultiplier(int multiplier);
int gamecore_getFastForwardMultiplier(void);

// Resets the per-game state to the core defaults, for example the
// fast-forward multiplier and the cheats flag. The launcher calls it
// before each game starts. App-wide state, such as the viewport bounds
// overlay, stays.
void gamecore_resetSessionState(void);

// Kills the running game and frees everything it made. After this call
// the core holds nothing of that game, so the launcher may start any
// game next, on this core or on another one. The launcher calls it only
// for a core that can do this. A core that cannot stops the process
// instead.
void gamecore_killSession(void);

// The log file of this session. NULL or "" turns the log off.
void gamecore_setDebugLogPath(const char *path);

#ifdef __cplusplus
}
#endif

#endif  // GAME_CORE_H
