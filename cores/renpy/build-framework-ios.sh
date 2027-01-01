#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-only
# Copyright (C) 2026 Mateo M. Additional terms apply: see ADDITIONAL-TERMS.md.

# Links the Ren'Py core frameworks for one SDK: Renpy7Core and
# Renpy8Core. renpy_app_bridge.m answers the launcher interface.
#
# On iOS, a core is the static libraries of renios, the iOS port of
# Ren'Py. The export list keeps Python, SDL and every other library
# inside the framework. MetalANGLE.framework, which the cores draw with,
# goes beside them.
#
# On macOS, a core is librenpython.dylib, the library that starts every
# Ren'Py game on a Mac. It goes inside the framework.
#
# The script does nothing when the frameworks match the pins and the
# bridge files. Xcode runs it before each build.
#
# Usage:
#   cores/renpy/build-framework-ios.sh [--sdk iphoneos|iphonesimulator|macosx]
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
DEPS="$ROOT/ios/Dependencies"
CORES="$DEPS/renpy-core"
# shellcheck source=cores/framework-common.sh
. "$ROOT/cores/framework-common.sh"
# shellcheck source=cores/cores.sh
. "$ROOT/cores/cores.sh"
read -ra VERSIONS <<<"$(core_versions Renpy)"

run_locked "$CORES.frameworks.lock" "$0" "$@"
parse_sdk "$@"
case "$SDK" in
    iphoneos)
        LIBS_DIR=renios/prebuilt/release
        ANGLE_SLICE=ios-arm64_armv7
        ;;
    iphonesimulator)
        LIBS_DIR=renios/prebuilt/debug
        ANGLE_SLICE=ios-arm64_i386_x86_64-simulator
        ;;
esac

"$ROOT/cores/renpy/fetch.sh"

TREE="$DEPS/build-$SDK-$ARCH"
SYSROOT="$(xcrun --sdk "$SDK" --show-sdk-path)"
CLANG=("$(xcrun --sdk "$SDK" -f clang)" -isysroot "$SYSROOT" -target "$TARGET")
ANGLE="$TREE/MetalANGLE.framework"

STAMP="$TREE/.renpy-frameworks"
WANT_STAMP="$( (echo "$MIN_OS" && cat "$CORES"/*/.fetched-pin "$0" "$ROOT/cores/renpy/check-framework.sh" \
    "$ROOT/cores/framework-common.sh" "$ROOT/cores/renpy/renpy_app_bridge.m" "$ROOT/cores/renpy/main.py" "$ROOT/cores/GameCore.h" \
    "$ROOT/cores/gamecore.exports" "$ROOT/cores/PrivacyInfo.xcprivacy") | shasum -a 256 | awk '{print $1}')"
BUILT=yes
for major in "${VERSIONS[@]}"; do
    [ -f "$TREE/Renpy${major}Core.framework/Renpy${major}Core" ] || BUILT=no
done
[ "$SDK" = macosx ] || [ -f "$ANGLE/MetalANGLE" ] || BUILT=no
if [ "$BUILT" = yes ] && [ "$(cat "$STAMP" 2>/dev/null)" = "$WANT_STAMP" ]; then
    exit 0
fi

TEMP="$(mktemp -d)"
trap 'rm -rf "$TEMP"' EXIT

# An app can hold only one MetalANGLE.framework, so both cores use the one
# of Ren'Py 8.
if [ "$SDK" != macosx ]; then
    rm -rf "$ANGLE"
    mkdir -p "$TREE"
    cp -R "$CORES/8/renios/Frameworks/MetalANGLE.xcframework/$ANGLE_SLICE/MetalANGLE.framework" "$ANGLE"
    rm -rf "$ANGLE/Headers" "$ANGLE/Modules" "$ANGLE/_CodeSignature"
    lipo "$ANGLE/MetalANGLE" -thin "$ARCH" -output "$ANGLE/MetalANGLE"
fi

build_core() {
    major="$1"
    NAME="Renpy${major}Core"
    CORE="$CORES/$major"
    FW="$TREE/$NAME.framework"
    WORK="$TEMP/$major"
    mkdir "$WORK"

    echo "[renpy-framework] Compiling the bridge..."
    "${CLANG[@]}" -O2 -Wall -Werror -fobjc-arc -DRENPY_MAJOR="$major" -I"$ROOT/cores" \
        -c "$ROOT/cores/renpy/renpy_app_bridge.m" -o "$WORK/bridge.o"

    echo "[renpy-framework] Linking $NAME..."
    start_framework "$FW"
    LINK=("${CLANG[@]}" -dynamiclib -install_name "@rpath/$NAME.framework/$NAME"
        "-Wl,-exported_symbols_list,$ROOT/cores/gamecore.exports" -o "$BIN_DIR/$NAME" "$WORK/bridge.o")
    if [ "$SDK" = macosx ]; then
        # codesign takes a library in this folder as code of the framework.
        mkdir -p "$BIN_DIR/Libraries"
        LIBRARY="$BIN_DIR/Libraries/librenpython.dylib"
        lipo "$CORE"/sdk/lib/py*-mac-universal/librenpython.dylib -thin "$ARCH" -output "$LIBRARY"
        install_name_tool -id @loader_path/Libraries/librenpython.dylib "$LIBRARY" 2>/dev/null
        codesign --force --sign - "$LIBRARY"
        "${LINK[@]}" "$LIBRARY" -framework AppKit -framework QuartzCore
    else
        # Python finds these classes by name. Only Ren'Py 7 uses VideoPlayer.
        # The bridge has its own IAPHelper, and Ren'Py 8 catches the error
        # when Age is missing.
        for class in Log VideoPlayer; do
            "${CLANG[@]}" -O2 -w -fobjc-arc -fmodules -c "$CORE/renios/$class.m" -o "$WORK/$class.o"
        done

        # Points the dlsym of SDL at glsym (renpy_app_bridge.m). The names must
        # have the same length, because this edits the object file.
        if [ "$major" = 7 ]; then
            SDL=libSDL2.a
            GL_OBJECT=SDL_uikitopengles.o
        else
            SDL=libSDL3.a
            GL_OBJECT=SDL_uikitopengles.m.o
        fi
        lipo "$CORE/$LIBS_DIR/$SDL" -thin "$ARCH" -output "$WORK/$SDL" 2>/dev/null ||
            cp "$CORE/$LIBS_DIR/$SDL" "$WORK/$SDL"
        (cd "$WORK" && ar -x "$SDL" "$GL_OBJECT" && chmod u+w "$GL_OBJECT")
        perl -0777 -pi -e 's/\0_dlsym\0/\0_glsym\0/ == 1 or die "the object file does not call dlsym\n"' "$WORK/$GL_OBJECT"
        (cd "$WORK" && ar -r "$SDL" "$GL_OBJECT" && ranlib "$SDL")

        LIBS=("$WORK/$SDL")
        for library in "$CORE/$LIBS_DIR"/lib*.a; do
            [ "$(basename "$library")" = "$SDL" ] || LIBS+=("$library")
        done
        for framework in AVFoundation AVKit AudioToolbox CoreAudio CoreBluetooth CoreGraphics CoreHaptics \
            CoreMotion CoreServices CoreVideo Foundation GameController ImageIO Metal MobileCoreServices \
            OpenGLES QuartzCore Security UIKit; do
            LIBS+=(-framework "$framework")
        done

        # Python and Ren'Py find their Objective-C classes by name, so -ObjC
        # keeps the ones that no code refers to.
        "${LINK[@]}" -ObjC -lc++ -Wl,-dead_strip -Wl,-w -Wl,-rpath,@loader_path/.. \
            "$WORK/Log.o" "$WORK/VideoPlayer.o" "${LIBS[@]}" \
            -F"$TREE" -framework MetalANGLE
    fi

    # launcher_main looks in this folder (renpy_app_bridge.m).
    BASE="$RES/RenpySupport/base"
    mkdir -p "$BASE/lib"
    cp -cR "$CORE"/sdk/lib/python* "$BASE/lib/"
    cp -cR "$CORE/sdk/renpy" "$BASE/"
    cp -c "$CORE/sdk/renpy.py" "$BASE/renpy_start.py"
    cp "$ROOT/cores/renpy/main.py" "$BASE/main.py"
    if [ "$SDK" = macosx ] && [ "$major" = 8 ]; then
        # The library that reads the text of a game aloud. Ren'Py 7 uses the
        # "say" program of macOS.
        lipo "$CORE/sdk/lib/py3-mac-universal/libprism.dylib" -thin "$ARCH" -output "$BASE/libprism.dylib"
        codesign --force --sign - "$BASE/libprism.dylib"
    fi

    # LICENSE.txt has the notices of all the libraries, then the text of each
    # license under a heading.
    jq -Rs '
        [splits("\n(?=[^\n]+\n(=|-)\\1{3,}\n)"; "")] as $parts
        | ($parts | map(startswith("GNU Lesser General Public License\n")) | index(true)) as $texts
        | [{name: "Ren'"'"'Py", license: "MIT, LGPL-2.1 and others", text: ($parts[:$texts] | join("\n"))}]
        + ($parts[$texts:] | map(split("\n") as $lines
            | {name: "Ren'"'"'Py: \($lines[0])", license: $lines[0], text: ($lines[2:] | join("\n"))}))' \
        "$CORE/sdk/LICENSE.txt" >"$WORK/licenses.json"

    finish_framework "$FW" "$NAME" "sh.mateo.empo.renpy${major}core" \
        "$(cut -d" " -f1 "$CORE/.fetched-pin")" "$WORK/licenses.json" "$(printf '\n\t<key>EmpoCoreMakesMipmaps</key><true/>')"

    "$ROOT/cores/renpy/check-framework.sh" --framework "$FW" --sdk "$SDK"
}

for major in "${VERSIONS[@]}"; do
    build_core "$major"
done
printf '%s\n' "$WANT_STAMP" >"$STAMP"
echo "[renpy-framework] Done"
