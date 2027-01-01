#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-only
# Copyright (C) 2026 Mateo M. Additional terms apply: see ADDITIONAL-TERMS.md.

# Fails when EasyRpgCore.framework exports a name that is not gamecore_*,
# or misses one, or was built for another platform.
#
# Usage:
#   cores/easyrpg/check-framework.sh [--sdk iphoneos|iphonesimulator|macosx]
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
# shellcheck source=cores/framework-common.sh
. "$ROOT/cores/framework-common.sh"
parse_sdk "$@"

NAME=EasyRpgCore
FW="$ROOT/ios/Dependencies/build-$SDK-$ARCH/$NAME.framework"
BIN="$FW/$NAME"

fail() {
    echo "error: $*" >&2
    exit 1
}

[ -f "$BIN" ] || fail "missing $BIN (run: cores/easyrpg/build-framework-ios.sh --sdk $SDK)"

EXPORTS=$(dyld_info -exports "$BIN" | awk '/^ *0x/ {print $2}' | sort -u)
DIFF=$(diff <(sort -u "$ROOT/cores/gamecore.exports") <(echo "$EXPORTS") || true)
[ -z "$DIFF" ] || fail "$NAME does not export the names of cores/gamecore.exports: $DIFF"

WANT_PLATFORM="$(platform_number "$SDK")"
otool -l "$BIN" | grep -Eq "platform ${WANT_PLATFORM}([[:space:]]|$)" ||
    fail "$NAME is not built for $SDK (platform $WANT_PLATFORM)"

RES="$(resources_dir "$FW" "$SDK")"
for f in Info.plist PrivacyInfo.xcprivacy licenses.json RTP/System/System.png; do
    [ -e "$RES/$f" ] || fail "$NAME.framework/$f missing"
done

echo "OK: $NAME.framework is closed for $SDK"
