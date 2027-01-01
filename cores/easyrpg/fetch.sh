#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-only
# Copyright (C) 2026 Mateo M. Additional terms apply: see ADDITIONAL-TERMS.md.

# Downloads the EasyRPG core that cores/easyrpg/.version pins, from the
# releases of mateo-m/easyrpg-apple-mobile, into
# ios/Dependencies/easyrpg-core. That repo's CI builds the release from a
# tagged public commit.
#
# The folder holds include/easyrpg_core.h, <sdk>/libeasyrpg.a and
# support/rtp. cores/easyrpg/build-framework-ios.sh links them with
# easyrpg_app_bridge.m.
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
PIN="$REPO_ROOT/cores/easyrpg/.version"
DEST="$REPO_ROOT/ios/Dependencies/easyrpg-core"
CORE_REPO=mateo-m/easyrpg-apple-mobile

# Xcode and a script can run this at the same time. lockf runs one at a
# time, and the second then finds the core in place.
if [ -z "${EASYRPG_CORE_LOCKED:-}" ]; then
    EASYRPG_CORE_LOCKED=1 exec lockf -k "$DEST.lock" "$0" "$@"
fi

# shellcheck disable=SC1090
. "$PIN"
if [ -z "${EASYRPG_CORE_VERSION:-}" ] || [ -z "${EASYRPG_CORE_SHA256:-}" ] || [ -z "${EASYRPG_CORE_ASSET:-}" ]; then
    echo "error: $PIN must set EASYRPG_CORE_VERSION, EASYRPG_CORE_SHA256 and EASYRPG_CORE_ASSET" >&2
    exit 1
fi

FETCHED="$EASYRPG_CORE_VERSION $EASYRPG_CORE_SHA256"
if [ "$(cat "$DEST/.fetched-pin" 2>/dev/null)" = "$FETCHED" ]; then
    exit 0
fi

WORK="$(mktemp -d "$DEST.XXXXXX")"
trap 'rm -rf "$WORK"' EXIT
mkdir "$WORK/core"
"$REPO_ROOT/tools/fetch-release.sh" \
    "https://github.com/$CORE_REPO/releases/download/$EASYRPG_CORE_VERSION/$EASYRPG_CORE_ASSET" \
    "$EASYRPG_CORE_SHA256" "$WORK/core"
printf '%s\n' "$FETCHED" >"$WORK/core/.fetched-pin"
rm -rf "$DEST"
mv "$WORK/core" "$DEST"
