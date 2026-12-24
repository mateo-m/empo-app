#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-only
# Copyright (C) 2026 Mateo M. Additional terms apply: see ADDITIONAL-TERMS.md.

# Copies the files of a release tarball into a folder that exists.
#
# Usage: tools/fetch-release.sh <url or file> <sha256> <folder>
#
# The worktrees of one Mac share the unpacked tarballs, so a new
# worktree does not download them again. `cp -c` makes APFS clones,
# which take no more disk space until a file changes.
set -euo pipefail

SOURCE="${1:?usage: $0 <url or file> <sha256> <folder>}"
SHA256="${2:?usage: $0 <url or file> <sha256> <folder>}"
DEST="${3:?usage: $0 <url or file> <sha256> <folder>}"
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
    if [ -f "$SOURCE" ]; then
        cp "$SOURCE" "$WORK/release.tar.gz"
    else
        echo "==> fetching $SOURCE"
        curl -fL --retry 3 -o "$WORK/release.tar.gz" "$SOURCE"
    fi
    echo "$SHA256  $WORK/release.tar.gz" | shasum -a 256 -c >/dev/null || {
        echo "error: $SOURCE does not match the sha256 $SHA256" >&2
        exit 1
    }
    mkdir "$WORK/files"
    tar -xzf "$WORK/release.tar.gz" -C "$WORK/files"
    mv "$WORK/files" "$ENTRY"
fi

# Each use renews the date, so this deletes only old releases. Another
# worktree can start to use one at this moment, so the date counts only
# under the lock of that release. A release in use stays.
touch "$ENTRY"
find "$CACHE" -mindepth 1 -maxdepth 1 -type d -mtime +14 | while IFS= read -r OLD; do
    NAME="$(basename "$OLD")"
    lockf -k -s -t 0 "$CACHE/${NAME%%.*}.lock" \
        find "$OLD" -maxdepth 0 -mtime +14 -exec rm -rf {} + || true
done

cp -cpR "$ENTRY/." "$DEST"
