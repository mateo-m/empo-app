<p align="center"><a href="https://discord.gg/m3YnpXMxrB"><img src="docs/media/empo-icon.png" alt="Empo icon" width="160" /></a></p>

# <p align="center"><a href="https://discord.gg/m3YnpXMxrB">Empo</a></p>

> <p align="center">Run RPG Maker, PSDK, and Ren'Py games on iPhone, iPad, and Mac.</p>

<p align="center">
  <a href="#license"><img alt="License" src="https://img.shields.io/badge/license-GPLv3-blue.svg" /></a>
  <a href="#status"><img alt="Status" src="https://img.shields.io/badge/status-pre--release-yellow.svg" /></a>
  <a href="#requirements"><img alt="Platform" src="https://img.shields.io/badge/platform-iOS%2026%2B%20%7C%20macOS%2026%2B-lightgrey.svg" /></a>
</p>

<p align="center"><a href="https://discord.gg/m3YnpXMxrB">Discord</a> · <a href="https://www.patreon.com/empo_app">Patreon</a></p>

Empo is a game launcher for iPhone, iPad, and Mac. It runs RPG Maker 2000, 2003, XP, VX, VX Ace, MV, and MZ games, Pokemon Essentials games, PSDK games, and [Ren'Py](https://www.renpy.org/) games. RPG Maker XP, VX, and VX Ace games run on [mkxp-z-apple-mobile](https://github.com/mateo-m/mkxp-z-apple-mobile), a fork of the [mkxp-z](https://github.com/mkxp-z/mkxp-z) engine for Apple devices. PSDK games run on [psdk-apple-mobile](https://github.com/mateo-m/psdk-apple-mobile), a build of LiteRGSS2 and SFML for Apple devices, with one Ruby for each PSDK release type. RPG Maker MV and MZ games bring their own JavaScript engine, and run in a web view. RPG Maker 2000 and 2003 games run on [easyrpg-apple-mobile](https://github.com/mateo-m/easyrpg-apple-mobile), a build of [EasyRPG Player](https://easyrpg.org/player/) for Apple devices. Ren'Py games run on Ren'Py 7 or Ren'Py 8, the version that fits the game.

The name's from _emporos_, ancient Greek for a traveler riding on someone else's ship.

## Demo

Import a game and play it:

https://github.com/user-attachments/assets/d19e44ff-c2ef-435f-b2fe-60f1c97890c8

Library view:

https://github.com/user-attachments/assets/1a6de8a7-b47c-4ad4-8df9-f028347dfb9c

In-game battle:

|                  Cinematic                  |                Battle                 |                  Overworld                  |
| :-----------------------------------------: | :-----------------------------------: | :-----------------------------------------: |
| ![Cinematic](docs/media/demo-cinematic.png) | ![Battle](docs/media/demo-battle.png) | ![Overworld](docs/media/demo-overworld.png) |

## Table of contents

- [Highlights](#highlights)
- [Status](#status)
- [How it works](#how-it-works)
- [Importing games](#importing-games)
- [Contributing](#contributing)
- [License](#license)
- [Credits](#credits)

## Highlights

- Plays games made for RGSS1 (XP), RGSS2 (VX), RGSS3 (VX Ace), modern mkxp-z forks, PSDK, RPG Maker 2000, 2003, MV, and MZ, and Ren'Py.
- **Seven Ruby versions in one app.** Empo includes Ruby 1.8, 1.9, and 3.1 for RPG Maker games, and Ruby 2.5, 3.0, 3.2, and 3.3 for PSDK games. Each game runs on the version it was written for. Newer Pokemon Essentials games that ship a `ruby300.dll` run on Ruby 3.1, and Empo rewrites their older syntax as needed. See [`ios/Empo/docs/multi-ruby.md`](ios/Empo/docs/multi-ruby.md).
- Imports games from folders or archives (`.zip`, `.7z`, `.rar`, JoiPlay's `.jgp`, self-extractable `.exe`).
- On-screen D-pad and action buttons you can move and resize. Layouts can differ per game and per screen orientation.
- Pause and resume from the library.
- Library with sort, search, grid/list views, and bulk delete.

## Status

Pre-release. Not on the App Store.

The app works end to end with RGSS1/2/3 games, modern mkxp-z forks, and PSDK games. Per-game compatibility reports are welcome (open an issue).

Each release on the [Releases page](https://github.com/mateo-m/empo-app/releases) has an unsigned `.ipa` file for iPhone and iPad. Install it with [AltStore](https://altstore.io), [SideStore](https://sidestore.io) or [Sideloadly](https://sideloadly.io). [Install Empo](https://empo.mateo.sh/install#iphone-and-ipad) shows how.

The release also has a disk image for a Mac with Apple silicon and macOS 14 or newer. Apple has not notarized it, so macOS blocks it the first time you open it. [Install Empo](https://empo.mateo.sh/install#mac) shows how to allow it.

AltStore/SideStore users can add Empo as a source for native update notifications:

```text
https://raw.githubusercontent.com/mateo-m/empo-app/main/altstore-source.json
```

### Limitations

- **One game per session on iPhone and iPad.** After you exit a Ruby game (RPG Maker XP, VX, VX Ace or PSDK) or a Ren'Py game, close Empo from the app switcher and reopen it to start a different one. RPG Maker 2000, 2003, MV, and MZ games do not have this limit. This limit stays until Ruby and Python can clear their state reliably. See [`ios/Empo/docs/multi-session.md`](ios/Empo/docs/multi-session.md).
- **Ogg and Theora movies only.** The engine skips MP4 and other formats without a message.
- **Windows-only code.** Some games call Windows functions that the engine's `win32_wrap.rb` does not copy. Those games can fail to load some files.

## How it works

```text
cores/                 One folder per core: its release pin, bridge, and framework build
ios/Empo/              The app (SwiftUI + UIKit for touch controls)
ios/Dependencies/      The downloaded core releases and ANGLE
docs/                  Notes on the harder parts
```

The [documentation site](https://empo.mateo.sh/) covers the rest: how to
install and play, what game developers can ship with a game, and how the harder parts of the
app work. The source is in [`docs/`](docs/README.md). To read it in a browser locally, run:

```sh
bun install
bun run docs:dev
```

## Importing games

Empo accepts these input shapes:

- A folder with a standard RPG Maker `Game.exe` and `Data/` layout.
- A PSDK game folder with `Game.rb` and `Game.yarb`.
- An RPG Maker 2000 or 2003 game folder with `RPG_RT.ldb` and `RPG_RT.lmt`.
- A Ren'Py game folder with `game/` and `renpy/`.
- A `.zip`, `.7z`, or `.rar` archive with the same content.
- A `.jgp` (JoiPlay Game Package) manifest that points at game files.

Drag any of these onto the Empo icon, share them from another app, or use the Files picker from the library's import button. Empo identifies the engine and its version, picks the correct game core, and the Ruby interpreter if the game uses Ruby, and extracts artwork from `Game.exe` if present. Empo writes everything to its sandbox, so the original imported folder stays unchanged.

## Contributing

Issues, ideas, and PRs are welcome. Game compatibility reports help the most: open an issue with the game title, the game version, and a description of what went wrong.

For build requirements, build steps, and PR guidelines, see [`CONTRIBUTING.md`](CONTRIBUTING.md).

## License

Copyright (C) 2026 Mateo M.

The code is under the [GPLv3](LICENSE), with [additional terms](ADDITIONAL-TERMS.md) that GPLv3 section 7 permits. If you publish a copy or a fork of Empo:

- Keep the text "Empo, Copyright (C) 2026 Mateo M., https://github.com/mateo-m/empo-app" on the licenses or credits screen of the app.
- Do not say or imply that you wrote Empo, in the app, in a store listing, or on a website.
- Use your own name and icon. The Empo name and logo are not under the GPL. See [`TRADEMARKS.md`](TRADEMARKS.md).
- Give each user the source code of the build that they got. The GPL does not permit closed-source libraries, such as ad SDKs, in the app.

The documentation is under [CC BY-NC-SA 4.0](LICENSE-DOCS.md). Versions before this change are under [GPLv2+](https://www.gnu.org/licenses/old-licenses/gpl-2.0.html). The engine, [mkxp-z](https://github.com/mkxp-z/mkxp-z), is under GPLv2+. The app shows the full dependency and font license set at **Settings → Open-source licenses**.

## Credits

- [Ancurio](https://github.com/Ancurio) for the original [mkxp](https://github.com/Ancurio/mkxp) engine.
- The [mkxp-z contributors](https://github.com/mkxp-z/mkxp-z/graphs/contributors) for keeping it alive on desktop.
- [JoiPlay](https://github.com/joiplay) for the [Ruby 1.8 cross-compilation work](https://github.com/joiplay/ruby) and the multi-Ruby dispatch model their RPG Maker plugin uses.
- [white-axe](https://github.com/white-axe) for [PR #304](https://github.com/mkxp-z/mkxp-z/pull/304), the Ruby 3.1 syntax-transform patches that mkxp-z-apple-mobile applies to its 3.1 build.
- [MGC](https://www.save-point.org/thread-3151.html) for the original H-Mode7 RPG Maker XP plugin. The [native port](https://github.com/mateo-m/hmode7-apple-mobile) re-implements it on mkxp-z's `Bitmap` and `Table` APIs.
- [Splendide Imaginarius](https://github.com/Splendide-Imaginarius) for the `win32_wrap.rb` extensions that keep Windows-only RPG Maker games loading on non-Windows targets.
