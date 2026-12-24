#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-only
# Copyright (C) 2026 Mateo M. Additional terms apply: see ADDITIONAL-TERMS.md.

# Copies the files of a release tarball into a folder that exists.
#
# Usage: tools/fetch-release.sh <url> <sha256> <folder>
#
# The worktrees of one Mac share the unpacked tarballs, so a new
# worktree does not download them again. `cp -c` makes APFS clones,
# which take no more disk space until a file changes.
set -euo pipefail

URL="${1:?usage: $0 <url> <sha256> <folder>}"
SHA256="${2:?usage: $0 <url> <sha256> <folder>}"
DEST="${3:?usage: $0 <url> <sha256> <folder>}"
CACHE="${EMPO_RELEASE_CACHE:-$HOME/Library/Caches/empo-releases}"
ENTRY="$CACHE/$SHA256"

# Two worktrees can ask for the same tarball at the same time. The
# second one waits, and then finds it in the cache.
if [ -z "${FETCH_RELEASE_LOCKED:-}" ]; then
    mkdir -p "$CACHE"
    FETCH_RELEASE_LOCKED=1 exec lockf -k "$ENTRY.lock" "$0" "$@"
fi

if [ ! -d "$ENTRY" ]; then
    rm -rf "$ENTRY".??????
    WORK="$(mktemp -d "$ENTRY.XXXXXX")"
    trap 'rm -rf "$WORK"' EXIT
    echo "==> fetching $URL"
    curl -fL --retry 3 -o "$WORK/release.tar.gz" "$URL"
    echo "$SHA256  $WORK/release.tar.gz" | shasum -a 256 -c >/dev/null || {
        echo "error: $URL does not match the sha256 $SHA256" >&2
        exit 1
    }
    mkdir "$WORK/files"
    tar -xzf "$WORK/release.tar.gz" -C "$WORK/files"
    mv "$WORK/files" "$ENTRY"
fi

# Each use renews the date, so this deletes only old releases.
touch "$ENTRY"
find "$CACHE" -mindepth 1 -maxdepth 1 -type d -mtime +14 -exec rm -rf {} +

cp -cpR "$ENTRY/." "$DEST"
