#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-only
# Copyright (C) 2026 Mateo M. Additional terms apply: see ADDITIONAL-TERMS.md.

# Copies the files of a release tarball into a folder that exists.
#
# Usage: tools/fetch-release.sh <url or file> <sha256> <folder>
#
# The worktrees of one Mac share the unpacked tarballs, so a new
# worktree does not download them again. `cp -c` makes APFS clones,
# which take no more disk space until a file changes. Between two disks,
# or on a disk that is not APFS, it makes a normal copy (see `man cp`).
set -euo pipefail

SOURCE="${1:?usage: $0 <url or file> <sha256> <folder>}"
SHA256="${2:?usage: $0 <url or file> <sha256> <folder>}"
DEST="${3:?usage: $0 <url or file> <sha256> <folder>}"

check_sha256() {
    local ACTUAL
    ACTUAL="$(shasum -a 256 "$1" | cut -d ' ' -f 1)"
    if [ "$ACTUAL" != "$SHA256" ]; then
        echo "error: $SOURCE has the sha256 $ACTUAL, but the pin has $SHA256" >&2
        exit 1
    fi
}

# A local build is for a test in one worktree, so it stays out of the
# cache. The copy is there because a build can replace the file between
# the check and `tar`.
if [ -f "$SOURCE" ]; then
    WORK="$(mktemp -d)"
    trap 'rm -rf "$WORK"' EXIT
    cp -c "$SOURCE" "$WORK/release.tar.gz"
    check_sha256 "$WORK/release.tar.gz"
    tar -xzf "$WORK/release.tar.gz" -C "$DEST"
    exit 0
fi

CACHE="${EMPO_RELEASE_CACHE:-$HOME/Library/Caches/empo-releases}"
# The name holds the URL too, so a pin with a new version and the old
# sha256 fails, and does not get the old release from the cache.
ENTRY="$CACHE/$(printf '%s %s' "$SOURCE" "$SHA256" | shasum -a 256 | cut -d ' ' -f 1)"

# Two worktrees can ask for the same tarball at the same time. The
# second one waits, and then finds it in the cache. `curl` and `tar`
# inherit the descriptor, so the lock stays until the last of them ends.
mkdir -p "$CACHE"
exec 9>>"$ENTRY.lock"
lockf 9

if [ ! -d "$ENTRY" ]; then
    rm -rf "$ENTRY".??????
    WORK="$(mktemp -d "$ENTRY.XXXXXX")"
    trap 'rm -rf "$WORK"' EXIT
    echo "==> fetching $SOURCE"
    curl -fL --retry 3 -o "$WORK/release.tar.gz" "$SOURCE"
    check_sha256 "$WORK/release.tar.gz"
    mkdir "$WORK/files"
    tar -xzf "$WORK/release.tar.gz" -C "$WORK/files"
    mv "$WORK/files" "$ENTRY"
fi

# Only a fetch adds a release, so a cleanup in each fetch is enough.
# Each use renews the date, so this deletes only old releases. Another
# worktree can start to use one at this moment, so the date counts only
# under the lock of that release. A release in use stays. The move comes
# first because an interrupted deletion must not leave a partial release
# under a name that the cache trusts. `find` fails when another worktree
# deletes a folder during the scan, and that must not stop this fetch.
touch "$ENTRY"
{ find -E "$CACHE" -mindepth 1 -maxdepth 1 -type d -mtime +14 \
    -regex '.*/[0-9a-f]{64}(\.[[:alnum:]]{6})?' || true; } | while IFS= read -r OLD; do
    NAME="$(basename "$OLD")"
    # shellcheck disable=SC2016
    lockf -k -s -t 0 "$CACHE/${NAME%%.*}.lock" bash -euc '
        [ -n "$(find "$1" -maxdepth 0 -mtime +14)" ] || exit 0
        TRASH="$(mktemp -d "$2.XXXXXX")"
        mv "$1" "$TRASH"
        rm -rf "$TRASH"
    ' _ "$OLD" "$CACHE/${NAME%%.*}" || true
done

cp -cpR "$ENTRY/." "$DEST"
