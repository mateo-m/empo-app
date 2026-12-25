#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-only
# Copyright (C) 2026 Mateo M. Additional terms apply: see ADDITIONAL-TERMS.md.

# Downloads the MV/MZ core that cores/mvmz/.version pins, from
# the releases of mateo-m/mvmz-apple-mobile, into
# ios/Dependencies/mvmz-core. That repo's CI builds the release from a
# tagged public commit.
#
# The folder holds include/mvmz_core.h and <sdk>/libmvmz.a. The MvmzCore
# target links them with mvmz_app_bridge.m.
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
PIN="$REPO_ROOT/cores/mvmz/.version"
DEST="$REPO_ROOT/ios/Dependencies/mvmz-core"
CORE_REPO=mateo-m/mvmz-apple-mobile

# Xcode and a script can run this at the same time. lockf runs one at a
# time, and the second then finds the core in place.
if [ -z "${MVMZ_CORE_LOCKED:-}" ]; then
    MVMZ_CORE_LOCKED=1 exec lockf -k "$DEST.lock" "$0" "$@"
fi

# shellcheck disable=SC1090
. "$PIN"
if [ -z "${MVMZ_CORE_VERSION:-}" ] || [ -z "${MVMZ_CORE_SHA256:-}" ] || [ -z "${MVMZ_CORE_ASSET:-}" ]; then
    echo "error: $PIN must set MVMZ_CORE_VERSION, MVMZ_CORE_SHA256 and MVMZ_CORE_ASSET" >&2
    exit 1
fi

FETCHED="$MVMZ_CORE_VERSION $MVMZ_CORE_SHA256"
if [ "$(cat "$DEST/.fetched-pin" 2>/dev/null)" = "$FETCHED" ]; then
    exit 0
fi

WORK="$(mktemp -d "$DEST.XXXXXX")"
trap 'rm -rf "$WORK"' EXIT
mkdir "$WORK/core"
"$REPO_ROOT/tools/fetch-release.sh" \
    "https://github.com/$CORE_REPO/releases/download/$MVMZ_CORE_VERSION/$MVMZ_CORE_ASSET" \
    "$MVMZ_CORE_SHA256" "$WORK/core"
printf '%s\n' "$FETCHED" >"$WORK/core/.fetched-pin"
rm -rf "$DEST"
mv "$WORK/core" "$DEST"
