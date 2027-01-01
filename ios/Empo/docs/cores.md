---
title: Cores
description: What a game core is, what it must export, and the rules a launcher follows to open one.
---

## What a core is

A core is one dynamic framework that holds a whole game engine. It carries
all that the engine needs, such as a Ruby or a Python, an SDL or SFML, and
assets. Empo has nine:

- `MkxpCore.framework`: mkxp-z, with Ruby 1.8, 1.9 and 3.1, on SDL2.
- `Psdk25Core.framework`, `Psdk30Core.framework`, `Psdk32Core.framework` and
  `Psdk33Core.framework`: LiteRGSS2 and LiteCGSS on SFML, each with one Ruby.
  Pokémon Studio compiles a game with Ruby 3.0 on Windows, 3.2 on a Mac and
  3.3 on Linux. PSDK games from December 2019 to about March 2021 use Ruby
  2.5. The app reads the version in `Game.yarb` and opens the core of that
  Ruby.
- `MvmzCore.framework`: a `WKWebView` for RPG Maker MV and MZ. Each of
  these games ships its own JavaScript engine, so the core holds no engine.
  It serves the game folder to the web view, and its `runtime.js` gives the
  game the NW.js names it reads, such as `require("fs")`.
- `EasyRpgCore.framework`: EasyRPG Player for RPG Maker 2000 and 2003, with
  the free RTP of the EasyRPG project.
- `Renpy7Core.framework` and `Renpy8Core.framework`: Ren'Py 7 with Python 2.7
  on SDL 2, and Ren'Py 8 with Python 3.12 on SDL 3. A game brings Python code
  of its own, and code for Python 2 does not run in Python 3. Only Python 3
  makes the folder `renpy/__pycache__`. Without it, the app reads the version
  in `game/script_version.txt`, or looks for the `.pyo` files of Python 2 in
  `renpy/`. Then it opens the core of that Python.

mkxp-z and LiteCGSS both declare a class named `ViewportElement` at global scope, and both
carry a full Ruby. Linking both into one binary makes them share those names.
A dynamic framework with an export list does not. That is why a core is a
framework and not a static library.

## What a build ships

A build carries one or more cores. `cores/cores.sh` lists every core, and each
build script, the "Embed the cores" phase, and `scripts/release.sh` read it.
The iOS app and the Mac app use the same list. The "Embed the cores" phase of
each app runs `scripts/embed-cores.sh`, which copies the frameworks into the
app. An empty `EMPO_CORES` ships every core. The script stops the build when
`EMPO_CORES` names an unknown core. Ship one core from the command line:

```sh
xcodebuild ... EMPO_CORES=Psdk30Core
```

The app reads its own bundle to find what it got. `GameCores.inThisBuild`
lists the cores whose framework is there, and the Game cores screen shows that
list. `GameCores.core(forGameAt:)` says which core a game folder needs. Empo
refuses a game whose core is absent in two places. The import stops and names
the missing core, and the library shows the same sentence when the player taps
the card.

`GameImportValidator` answers a different question: are these files a game.
It must not ask which cores the build has. `GameCatalog` calls it on every scan
and can delete a container it calls invalid, and a missing core is not a broken
game.

## What a core tells the app

Each core has a Swift type in `ios/Empo/src/Cores/<Name>/` that conforms to
`GameCore` (`ios/Empo/src/Cores/GameCore.swift`). The rest of the app asks
that type and never names a core, a language or an engine. The type answers:

- which folders are its games, and what an archive probe extracts to find them
- how an import checks a game, and what it does after the files land
- the title and the title picture of a game
- the JoiPlay archive types it runs
- its settings page, and the settings it sends when a game starts
- a warning to show before a game starts
- the four keys of the builtin button grid
- the rows of the Runtime section in Game Info
- whether it answers the cheat toggle, and whether a game can start in place
  of a paused game
- the tool the games were made with, `madeWith`, such as "RPG Maker" or
  "PSDK". The Game cores screen shows one group for each tool, and the user
  opens a group to read about its cores.

The first core in `GameCores.all` that accepts a folder runs it. To add a core,
add its bridge in `cores/<core>/`, its framework and its type, then add the
type to that list.

Ruby loads only bytecode of its own version, and Pokémon Studio compiles a
release with Ruby 3.0 on Windows, 3.2 on a Mac and 3.3 on Linux. So there is
one PSDK core for each Ruby. `PsdkCore.all` lists them, and each core accepts
only a game whose `Game.yarb` has its version. The Ruby 3.0 core also takes
each PSDK folder that no core can run, and the import refuses it there. A
release compiled with `--no-yarb` has plain Ruby and no `Game.yarb`, so it
runs on the Ruby 3.0 core. Ruby
3.0 also reads Ruby 3.0 bytecode compiled by hand on 64-bit Linux or a Mac.

The PSDK core lives in its own repo, `psdk-apple-mobile`. Each release holds
`libpsdk<NN>.a` for each Ruby: one object with the Ruby, its extensions,
LiteRGSS2, LiteCGSS, SFML, OpenAL Soft and OpenSSL, which defines only the
names of `psdk_core.h`. `cores/psdk/.version` pins the release.
`cores/psdk/build-framework-ios.sh` links each library with
`psdk_app_bridge.cpp`, which answers the launcher interface with the core's
calls, into `Psdk<NN>Core.framework`. Xcode runs it before each build.

Each PSDK framework carries its own SFML, with the Objective-C classes
`SFAppDelegate`, `SFView` and `SFViewController`. Objective-C keeps one class
for each name in a process, so a second PSDK core must not open in a process.
It cannot. A game process opens one core, and the app never ends a Ruby
game, so it never opens a second Ruby core (`multi-session.md`).

PSDK releases from December 2019 to about March 2021 carry Ruby 2.5 bytecode.
They were written for LiteRGSS 1 and play sound only through FMOD, a
closed-source Windows library. The 2.5 core claims only Ruby 2.5 bytecode, and
its support folder adds two Ruby files. `litergss1.rb` puts the LiteRGSS 1
`Graphics`, `Input`, `Mouse` and `Viewport` calls back on top of LiteRGSS2.
`RubyFmod.rb` gives the FMOD calls of those games, and plays the sound through
SFMLAudio. Each support folder also holds `compat.rb`, the fixes for things
released games do, which the core loads before the game.

The MV and MZ core lives in its own repo, `mvmz-apple-mobile`. Each release
holds `libmvmz.a`, which defines only the names of `mvmz_core.h`.
`cores/mvmz/.version` pins the release, and
`cores/mvmz/fetch.sh` downloads it before the MvmzCore target builds.
The target links the library with `mvmz_app_bridge.m`, which puts the web view
in its own window and in the launcher's region, and answers the launcher
interface with the core's calls.

The EasyRPG core lives in its own repo, `easyrpg-apple-mobile`. Each release
holds `libeasyrpg.a`, which defines only the names of `easyrpg_core.h`, and
the free RTP in `support/rtp`. `cores/easyrpg/.version` pins the release.
`cores/easyrpg/build-framework-ios.sh` links the library with
`easyrpg_app_bridge.m`, which shows each picture of the game in a layer, and
copies the RTP into the framework. Xcode runs it before each build. The core
gives the Player the RTP folder, and the Player looks there for each file
that the game does not have. The free RTP has only a part of the files of the
RPG Maker one.

The Ren'Py cores have no repo of their own. renpy.org publishes static iOS
libraries for each Ren'Py release (`renios`), and the SDK of the same release
holds Ren'Py's Python files and `librenpython.dylib`, which runs every Ren'Py
game on a Mac. `cores/renpy/.version` pins both by checksum, for Ren'Py 7 and
for Ren'Py 8.
`scripts/update-pins.sh` reads GitHub releases only, so change this pin by
hand. `cores/renpy/build-framework-ios.sh` links the libraries of each release
with `renpy_app_bridge.m` into a framework, and copies the Python files into its
`RenpySupport` folder. A core runs every game with its own Ren'Py, not with the
`renpy/` folder that the game brings. So `Renpy7Core` also runs the games of
Ren'Py 6.

On a Mac, `librenpython.dylib` is in the framework, and Ren'Py draws with
Apple's OpenGL in the window that SDL makes. Empo Player and `Renpy8Core` each
have SDL 3, so the log of a Ren'Py 8 game starts with a warning about two classes named
`SDL3_Rumble…`. Only Empo Player uses them: it reads the controllers, and the
bridge turns them off in the core.

On iOS, Ren'Py draws with MetalANGLE, which renpy.org ships as a dynamic
framework, so `scripts/embed-cores.sh` puts one `MetalANGLE.framework` beside
the two cores. SDL looks up the OpenGL functions with `dlsym(RTLD_DEFAULT)`, which finds
Apple's OpenGLES in an app. The build script renames that one symbol in SDL's
object file to `glsym`, and the bridge answers it from MetalANGLE.

Ren'Py saves in `saves/` in the game folder, which `PortableGameSaves` backs
up and keeps. Ren'Py on a computer keeps a copy of the saves in `game/saves/`,
and the import moves that folder to `saves/`.

Ren'Py signs each save with a private key that all its games share, and asks
the person before it loads a save with an unknown signature. So it asks about
a save from another device. `RenpyCore.launch` names the folder of the key. It
is in the app group, because the app and the game process each have their own
`Library`, and a second key would make Ren'Py ask about the person's own
saves. It is not in Documents, which Empo shows in the Files app.

The compiled scripts of a game from an earlier Ren'Py 8 can hold the developer's
test cases in a form that Ren'Py 8.6 cannot read, so `cores/renpy/main.py` skips
them.

Ren'Py turns on developer mode for a game without `game/script_version.txt`,
which only a packaged game has. That mode stops the game on mistakes that a
player can ignore, so `main.py` keeps it off. A game can still turn it on.

On iOS, Ren'Py 7 opens a web link with `openURL:`, which iOS refuses. So
`main.py` hands each link to `EmpoRenpyLink` in the bridge, which asks the
system to open it. Ren'Py 8 and the Mac use the same way.

Every core exports the same `gamecore_*` names. Each forwarder looks the name
up in the one core it opened, so the names do not meet.

`cores/GameCore.h` uses no engine's names, file formats or terms. A
setting that only some cores know goes through `gamecore_setSetting` as text.
Each core's app type in `ios/Empo/src/Cores` sends it in `launch(_:)`, and
each core's bridge lists its keys and turns them into its engine's own calls.
For example, the PSDK, MV and MZ, and EasyRPG bridges take `smoothScaling` as
`1` or `0`. The mkxp bridge takes the whole display overlay as
`configOverlay`, a JSON object of `mkxp.json` keys. The debug overlay shows
the lines of `gamecore_getDetails`, which the core writes.

`scripts/audit-ipa.sh` audits the cores it finds in the bundle. Pass
`--cores "MkxpCore Psdk30Core"` to demand an exact set.

## What a core exports

A core exports the functions of `cores/GameCore.h` and nothing else. Each
core links with the export list `cores/gamecore.exports`, so the link fails
when the bridge leaves a function out.

`cores/GameCore.h` is the only list of the core functions and the setting
keys. `bun tools/gamecore/generate.ts` reads it and writes the export list,
`GameCoreFunctions.h`, and the XPC relay of the game process
(`GameCoreRelay.h`, `GameCoreRelayService.m`, and `GameCoreRelayClient.m`).
Run it after each change to `GameCore.h`. CI fails when its output differs
from the files in git.

No core exports a Ruby name, an SDL name or an SFML name, and no core imports
one either. The `check-framework.sh` of the mkxp, PSDK, EasyRPG and Ren'Py
cores fails the build when a core exports another name. The scripts of the
mkxp, PSDK and Ren'Py cores also fail on such an import, and when a core
leaves the two-level namespace, because a flat namespace would let a second
core bind to the first core's names.

## What a launcher setting means for each core

Empo sends every core the same shared settings. Each core answers with what
its own engine has. The PSDK cores answer four:

| Setting | What a PSDK core does |
| --- | --- |
| Fixed aspect ratio | `placeOutputRegion` fits the picture in the launcher's region and centres it. |
| Smooth scaling | The SFML fork reads the flag in the `sf::Texture` constructor, so every picture the game makes after that is smooth. The game's own resolution goes up to the screen with the GL viewport, so the filter of each texture decides how the whole picture looks. A texture reads the flag once, so a new value needs a restart. |
| Touch acts as mouse | LiteRGSS2 sends touches to a game that reads them. In a game that reads only the mouse, the first finger moves the mouse and holds the left button. While the switch is off, no touch reaches the game. |
| Fast forward | The core's `compat.rb` multiplies the frame rate that `Graphics::FPSBalancer` reads. The balancer divides the real clock by that rate and runs that many game frames, so the game runs faster and still draws at the same rate. A new value applies while the game runs. |

The MV and MZ core answers two:

| Setting | What the MV and MZ core does |
| --- | --- |
| Smooth scaling | Off, the core's `runtime.js` draws the canvas with `image-rendering: pixelated`. A new value needs a restart. |
| Fast forward | MV runs one update for each `SceneManager._deltaTime` seconds, so `runtime.js` divides it. MZ runs the count that `SceneManager.determineRepeatNumber` returns for each frame, so `runtime.js` multiplies it. A new value applies while the game runs. |

The MV and MZ core always fits the picture in the region. The game keeps
its own proportions inside the web view, and it maps touches through that
fit, so the core has no fixed aspect ratio setting.

The EasyRPG core answers three:

| Setting | What the EasyRPG core does |
| --- | --- |
| Smooth scaling | The bridge sets the magnification filter of the layer to linear or nearest. |
| Touch acts as mouse | The bridge sends a touch on the picture as the mouse with its left button. Only games with a patch that reads the mouse, such as the Maniac Patch, use it. |
| Fast forward | The core sets the speed of EasyRPG Player's own game clock. A new value applies while the game runs. |

The Ren'Py core answers none of them. It always fits the picture in the
region, and Ren'Py games read touches and have their own Skip and their own
settings. Its settings page has only the layout.

The other rows belong to mkxp-z: render scale, font scale, frame skip, solid
fonts, postload scripts, the path cache, the in-game keyboard, JoiPlay
compatibility, the Ruby version and network access. Each core puts its own
settings page together in `settingsPage(_:)`, from the shared sections in
`GameSettingsSections.swift` and its own. The rows only mkxp-z reads live in
`ios/Empo/src/Cores/Mkxp`.

The shared settings, smooth scaling and fixed aspect ratio included, live in
`EmpoState/game_settings.json`. A core that reads the game's own display
values gives them in `displayDefaults(for:)`, and the settings page shows
them until the user changes a row. The mkxp core reads them from
`Game/mkxp.json`. `EmpoState/mkxp.json` holds only the settings that only
mkxp-z has. Older builds kept smooth scaling and fixed aspect ratio there for
every game. `ManagedMkxpConfig.migrateDisplaySettingsIfNeeded` moves them to
`game_settings.json` when the game starts or its settings open.

A core that wants a save folder that games share names it in
`sharedDataFolder(for:)`, as a path under `Documents/Data/`. The app makes the
folder and sends it as `userDataDirectory`. The mkxp core names the folder
that desktop mkxp-z uses, from `dataPathOrg`, `dataPathApp` and the
`Game.ini` title. The other cores name no folder, because their games keep
their saves in their own folder. They get `NULL`.

## What the engine asks the bridge

Nothing. A core never calls the launcher, and no core repo names Empo. Each
core repo has a check that fails on a launcher name or a weak host function.
The bridge sets each value and each callback through the engine's own
interface:

| Core | Bridge in this repo | Engine interface, from the core's release |
| --- | --- | --- |
| MkxpCore | `cores/mkxp/mkxp_app_bridge.c` | `include/app_bridge.h` |
| The PSDK cores | `cores/psdk/psdk_app_bridge.cpp` | `psdk_core.h` |
| MvmzCore | `cores/mvmz/mvmz_app_bridge.m` | `mvmz_core.h` |
| EasyRpgCore | `cores/easyrpg/easyrpg_app_bridge.m` | `easyrpg_core.h` |
| The Ren'Py cores | `cores/renpy/renpy_app_bridge.m` | Python's C API, and SDL's own functions |

The MvmzCore and EasyRpgCore bridges place the picture of the game with
`cores/picture_rect.h`.

## One interface for every core

`cores/GameCore.h` is the one interface between a launcher and a core. It
names no engine. Every bridge includes it and defines each function under the
same `gamecore_` name, so the compiler checks each signature against it.

## How a launcher opens a core

1. Open the framework binary with `dlopen(path, RTLD_NOW | RTLD_LOCAL)`.
   `RTLD_LOCAL` keeps the core's names out of the global namespace, so a
   second core opened later cannot bind to them.
2. Read each bridge function with `dlsym` on that handle, never with
   `RTLD_DEFAULT`.
3. Open the core when the user picks a game, not at launch. A core that is
   never picked is never loaded.

Empo does step 2 through `ios/Empo/src/App/AppCoreForwarders.c`. It makes a
forwarder for each function of `GameCoreFunctions.h`. Every `gamecore_*`
call in the app lands in a forwarder.

When the game runs in the app, the forwarder asks the open core for the same
name. A call made before the core opens aborts with the name it wanted,
because a silent no-op would hide a build mistake until a game misbehaved.

When the game runs in a game process, the forwarder calls the `gameprocess_*`
function of the same name in `GameProcessClient.m`. The app opens no core and
does not use `dlsym`. A call made before the process connects waits, and goes
to the process when it connects. A call outside a session goes nowhere. The
getters answer from the last status that the process sent. The game process,
Empo Player on macOS, and the mkxp test host open the core with steps 1 and 2
through `EmpoCoreOpen` in `GameProcess/GameCoreForwarders.c`. There too, a call
made before the core opens aborts with the name it wanted.

## Which thread runs the game

The cores differ, and no choice is free.

Call `gamecore_run_app` on the main thread, from a run loop callout such as
`RunLoop.main.perform`. Do not call it from a block on the main dispatch queue.
The mkxp core, and a PSDK core on macOS, hold the thread until the game ends,
so that queue would never drain. The RGSS thread of mkxp-z then deadlocks the
first time it reads the screen scale, which `dispatch_sync`s to the main queue. SDL's
nested `runMode:beforeDate:` inside `SDL_PumpEvents` drains a run loop
normally, which is why the callout works.

`psdk_run`, which is a PSDK core's own entry point and not part of the
launcher interface, runs on a worker thread and needs a 16 MB stack. SFML marshals
every UIKit call to the main thread with `dispatch_sync`, so the main thread
has to stay in its run loop and answer them. Ruby's parser and the PSDK boot
scripts also recurse past the default 512 KB worker stack.

The MV and MZ `gamecore_run_app` gets the web view from `mvmz_start` and returns. WebKit runs
the game in its own processes, and the main thread only answers WebKit. WebKit
suspends the page of a web view that is in no visible window, so the bridge
shows its window at once, under the Empo window.

The EasyRPG `gamecore_run_app` starts the game with `easyrpg_start` and
returns. The game runs on a thread of the core, and gives each picture to the
bridge there. The bridge keeps the newest picture and shows it on the main
thread, so a busy main thread skips pictures and never slows the game.

The Ren'Py `gamecore_run_app` holds the main thread until the game ends, like
the mkxp one. Ren'Py, its Python and SDL all run there. SDL pumps the run loop
between two frames, so the launcher's code runs there too. On iOS, a paused
Ren'Py waits for SDL's foreground event in the same loop.

Ren'Py raises `SystemExit` when a game quits, and Python answers that with
`exit()`, which would end Empo too. `cores/renpy/main.py` catches it, so
`gamecore_run_app` returns.

## Where a core keeps its own files

A core reads its assets from its own bundle. `filesystemImplIOS.mm` calls
`dladdr` on one of its own functions, takes the folder that holds that image,
and reads `Assets.bundle` there. So the shaders, the fonts, the preload and
postload scripts and the Ruby standard library all ship inside
`MkxpCore.framework`, and the app ships none of them. The app keeps only its
own files, such as `cacert.pem` and the splash icons.

The EasyRPG bridge finds the `RTP` folder in its own bundle. EasyRPG Player
keeps its settings in `EasyRpgCore` in the Application Support folder of the
app.

The launcher still owns the game's own folder. `getDefaultGameRoot` reads the
main bundle, and Empo hands the path in with `gamecore_setGamePath`.

## What the launcher reads before it opens a core

Empo has to reject a game its core cannot run, and import runs off the main
thread before any core is open. So the answer cannot come from a bridge call.
`cores/mkxp/build-framework-ios.sh` writes `EmpoCoreRGSSVersionMask` into
the framework's `Info.plist` from the same build flag the engine reads, and
`MkxpCore.rgssVersionMask` reads the key from the bundle.

Each `build-framework-ios.sh` script also writes `EmpoCoreVersion`, which names
the engine source the core was linked from. The Game cores screen shows it.

`cores/renpy/build-framework-ios.sh` writes `EmpoCoreMakesMipmaps`. On iOS, a
game process keeps most textures in memory that the app lends it
(`GameProcess/AppMemory.m`), and a texture there has no mipmaps. With this key,
a texture that has mipmaps stays in the small memory of the game process. So
`cores/renpy/main.py` loads the pictures of a game without mipmaps there, and
only effects such as blur make a texture with them.

## One core in each process

Each game process opens one core (`multi-session.md`). The app opens a second
core only after `gamecore_killSession`, which only the MV and MZ core and the
EasyRPG core support. Two cores in one process load without binding to each other, and
`cores/mkxp/test-host/host.m` proves that with `MKXP_ALSO_OPEN`. Two cores
cannot run at once. Both want the working directory, the signal handlers, the
audio device and the main thread.

Objective-C registers every class by name for the whole process, also when
its symbol is hidden. `scripts/audit-ipa.sh` fails a release when the app or
two cores declare the same class name. It counts every core but MvmzCore and
EasyRpgCore as one, because no two of them open in a process. The four PSDK cores share
SFML's classes, and MkxpCore and the Ren'Py cores share SDL's.

## Which source a release names

Each core but the Ren'Py cores comes from a release of its own engine repo,
and the tag in its `.version` file names the source. The engine repos hold no
launcher code. Everything that wraps a core for Empo is in `cores/<core>/`:
the pin, the fetch script, the bridge, and the framework build. `MkxpCore`
comes from `mkxp-z-apple-mobile` (`cores/mkxp/.version`). The PSDK cores come
from `psdk-apple-mobile` (`cores/psdk/.version`). `MvmzCore` comes from
`mvmz-apple-mobile` (`cores/mvmz/.version`). `EasyRpgCore` comes from
`easyrpg-apple-mobile` (`cores/easyrpg/.version`). Each release workflow
builds from the tagged commit, so anyone can check out the source that built
the shipped binary. The Ren'Py cores come from the Ren'Py releases on renpy.org
that `cores/renpy/.version` names, and renpy.org publishes the source of each
release beside it.

In each core, `EmpoCoreVersion` holds the release tag that the core's
`.version` file pins, for example `v1`, or the Ren'Py version. The Game cores screen shows it.

## How the framework stays fresh

MkxpCore links again before a build when the engine pin, the ANGLE pin or
the script changes. The PSDK cores link again when the core pin, the ANGLE
pin, the script or the bridge changes. EasyRpgCore links again when the core
pin, the script or the bridge changes. The Ren'Py cores link again when their
pins, the scripts or the bridge change. A stamp next to each framework records
them.
