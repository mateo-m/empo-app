#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-only
# Copyright (C) 2026 Mateo M. Additional terms apply: see ADDITIONAL-TERMS.md.

# Downloads the Ren'Py releases that cores/renpy/.version pins from
# renpy.org into ios/Dependencies/renpy-core/<major version>.
#
# Each folder holds two packages of its release. renios is the iOS port:
# static libraries, MetalANGLE.framework and a few Objective-C files.
# sdk has the Python files of the engine and of Python itself.
# cores/renpy/build-framework-ios.sh links and packs them.
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
PIN="$REPO_ROOT/cores/renpy/.version"
DEST="$REPO_ROOT/ios/Dependencies/renpy-core"

# shellcheck source=cores/renpy/.version
. "$PIN"
# shellcheck source=cores/cores.sh
. "$REPO_ROOT/cores/cores.sh"
# shellcheck source=cores/framework-common.sh
. "$REPO_ROOT/cores/framework-common.sh"

run_locked "$DEST.lock" "$0" "$@"

mkdir -p "$DEST"
WORK="$(mktemp -d "$DEST/.fetch.XXXXXX")"
trap 'rm -rf "$WORK"' EXIT
for major in $(core_versions Renpy); do
    version="RENPY${major}_VERSION"
    renios="RENPY${major}_RENIOS_SHA256"
    sdk="RENPY${major}_SDK_SHA256"
    if [ -z "${!version:-}" ] || [ -z "${!renios:-}" ] || [ -z "${!sdk:-}" ]; then
        echo "error: $PIN must set $version, $renios and $sdk" >&2
        exit 1
    fi

    FETCHED="${!version} ${!renios} ${!sdk}"
    if [ "$(cat "$DEST/$major/.fetched-pin" 2>/dev/null)" = "$FETCHED" ]; then
        continue
    fi

    NEW="$WORK/$major"
    mkdir -p "$NEW/renios" "$NEW/sdk" "$NEW/core"
    URL="https://www.renpy.org/dl/${!version}/renpy-${!version}"
    "$REPO_ROOT/tools/fetch-release.sh" "$URL-renios.zip" "${!renios}" "$NEW/renios"
    "$REPO_ROOT/tools/fetch-release.sh" "$URL-sdk.zip" "${!sdk}" "$NEW/sdk"
    mv "$NEW/renios/renios/prototype" "$NEW/core/renios"
    mv "$NEW/sdk/renpy-${!version}-sdk" "$NEW/core/sdk"
    printf '%s\n' "$FETCHED" >"$NEW/core/.fetched-pin"
    rm -rf "${DEST:?}/$major"
    mv "$NEW/core" "$DEST/$major"
done
