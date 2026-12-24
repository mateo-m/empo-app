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

check_sha256() {
    echo "$SHA256  $1" | shasum -a 256 -c >/dev/null || {
        echo "error: $SOURCE does not match the sha256 $SHA256" >&2
        exit 1
    }
}

if [ -d "$ENTRY" ]; then
    # A local file can change while its pin stays the same.
    if [ -f "$SOURCE" ]; then
        check_sha256 "$SOURCE"
    fi
else
    rm -rf "$ENTRY".??????
    WORK="$(mktemp -d "$ENTRY.XXXXXX")"
    trap 'rm -rf "$WORK"' EXIT
    TARBALL="$WORK/release.tar.gz"
    if [ -f "$SOURCE" ]; then
        # A build can replace the file between the check and `tar`.
        cp -c "$SOURCE" "$TARBALL"
    else
        echo "==> fetching $SOURCE"
        curl -fL --retry 3 -o "$TARBALL" "$SOURCE"
    fi
    check_sha256 "$TARBALL"
    mkdir "$WORK/files"
    tar -xzf "$TARBALL" -C "$WORK/files"
    mv "$WORK/files" "$ENTRY"
fi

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
