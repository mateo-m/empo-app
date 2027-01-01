#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-only
# Copyright (C) 2026 Mateo M. Additional terms apply: see ADDITIONAL-TERMS.md.

# Links EasyRpgCore.framework for one SDK.
#
# It is libeasyrpg.a from the EasyRPG core release that
# cores/easyrpg/.version pins, and easyrpg_app_bridge.m, which answers the
# launcher interface with the core's calls. The export list keeps every
# library of the core inside the framework.
#
# The script does nothing when the framework matches the core pin and the
# bridge files. Xcode runs it before each build.
#
# Usage:
#   cores/easyrpg/build-framework-ios.sh [--sdk iphoneos|iphonesimulator|macosx]
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
DEPS="$ROOT/ios/Dependencies"
CORE="$DEPS/easyrpg-core"
# shellcheck source=cores/framework-common.sh
. "$ROOT/cores/framework-common.sh"

run_locked "$CORE.framework.lock" "$0" "$@"
parse_sdk "$@"

"$ROOT/cores/easyrpg/fetch.sh"

CORE_VERSION="$(cut -d" " -f1 "$CORE/.fetched-pin")"
NAME=EasyRpgCore
TREE="$DEPS/build-$SDK-$ARCH"
FW="$TREE/$NAME.framework"
SYSROOT="$(xcrun --sdk "$SDK" --show-sdk-path)"
CLANG="$(xcrun --sdk "$SDK" -f clang)"

STAMP="$TREE/.easyrpg-framework"
WANT_STAMP="$( (echo "$MIN_OS" && cat "$CORE/.fetched-pin" "$0" \
    "$ROOT/cores/framework-common.sh" "$ROOT/cores/easyrpg/easyrpg_app_bridge.m" "$ROOT/cores/GameCore.h" "$ROOT/cores/picture_rect.h" "$ROOT/cores/gamecore.exports" "$ROOT/cores/PrivacyInfo.xcprivacy") | shasum -a 256 | awk '{print $1}')"
if [ -f "$FW/$NAME" ] && [ "$(cat "$STAMP" 2>/dev/null)" = "$WANT_STAMP" ]; then
    exit 0
fi

LIBS=(-lc++ -lz -framework Foundation -framework CoreFoundation -framework CoreGraphics
    -framework QuartzCore -framework AudioToolbox)
if [ "$SDK" = macosx ]; then
    LIBS+=(-framework AppKit)
else
    LIBS+=(-framework UIKit)
fi

start_framework "$FW"
echo "[easyrpg-framework] Linking $NAME..."
"$CLANG" -dynamiclib -isysroot "$SYSROOT" -target "$TARGET" -arch "$ARCH" -O2 -fobjc-arc \
    -Wall -Werror -I"$ROOT/cores" -I"$CORE/include" \
    -install_name "@rpath/$NAME.framework/$NAME" \
    -Wl,-exported_symbols_list,"$ROOT/cores/gamecore.exports" \
    -o "$BIN_DIR/$NAME" \
    "$ROOT/cores/easyrpg/easyrpg_app_bridge.m" "$CORE/$SDK/libeasyrpg.a" "${LIBS[@]}"

# easyrpg_app_bridge.m gives the core this folder.
cp -R "$CORE/support/rtp" "$RES/RTP"

finish_framework "$FW" "$NAME" sh.mateo.empo.easyrpgcore "$CORE_VERSION" "$CORE/licenses.json"

"$ROOT/cores/easyrpg/check-framework.sh" --sdk "$SDK"
printf '%s\n' "$WANT_STAMP" >"$STAMP"
echo "[easyrpg-framework] Done"
