#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-only
# Copyright (C) 2026 Mateo M. Additional terms apply: see ADDITIONAL-TERMS.md.

# Fail when a Ren'Py core stops being a closed boundary, or lacks a file
# that it needs.
#
# Usage:
#   cores/renpy/check-framework.sh --framework <path> --sdk <sdk>
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
# shellcheck source=cores/framework-common.sh
. "$REPO_ROOT/cores/framework-common.sh"
if [ "$#" -ne 4 ] || [ "$1" != --framework ] || [ "$3" != --sdk ]; then
    echo "usage: $0 --framework <path> --sdk <sdk>" >&2
    exit 2
fi
FW="$2"
SDK="$4"
NAME="$(basename "$FW" .framework)"
BIN="$FW/$NAME"

fail() {
    echo "error: $*" >&2
    exit 1
}

EXPORTS=$(dyld_info -exports "$BIN" | awk '/^ *0x/ {print $2}' | sort -u)
DIFFERENCE=$(comm -3 <(sort -u "$REPO_ROOT/cores/gamecore.exports") <(echo "$EXPORTS"))
[ -z "$DIFFERENCE" ] ||
    fail "$NAME does not export the names of cores/gamecore.exports: $(xargs <<<"$DIFFERENCE")"

otool -hv "$BIN" | grep -q TWOLEVEL || fail "$NAME must stay two-level namespace"

RES="$(resources_dir "$FW" "$SDK")"
PLATFORM="platform $(platform_number "$SDK")([[:space:]]|$)"
if [ "$SDK" = macosx ]; then
    LIBRARY="$FW/Versions/A/Libraries/librenpython.dylib"
else
    LIBRARY="$FW/../MetalANGLE.framework/MetalANGLE"
fi
# The MetalANGLE for a device has the older load command.
[ "$SDK" != iphoneos ] || PLATFORM="$PLATFORM|LC_VERSION_MIN_IPHONEOS"
for binary in "$BIN" "$LIBRARY"; do
    otool -l "$binary" | grep -Eq "$PLATFORM" ||
        fail "$binary is not built for $SDK"
done

for f in Info.plist PrivacyInfo.xcprivacy licenses.json RenpySupport/base/main.py \
    RenpySupport/base/renpy/common RenpySupport/base/lib; do
    [ -e "$RES/$f" ] || fail "$NAME.framework has no $f"
done

echo "OK: $NAME.framework is closed for $SDK"
