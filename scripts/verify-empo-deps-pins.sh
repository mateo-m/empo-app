#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-only
# Copyright (C) 2026 Mateo M. Additional terms apply: see ADDITIONAL-TERMS.md.

# Verify ios dependency pins resolve to published releases: ANGLE in
# empo-deps, the mkxp-z core in mkxp-z-apple-mobile, the PSDK core in
# psdk-apple-mobile, the MV/MZ core in mvmz-apple-mobile, the EasyRPG core in
# easyrpg-apple-mobile.
#
# Usage:
#   scripts/verify-empo-deps-pins.sh
#   REQUIRE_PUBLISHED=1 scripts/verify-empo-deps-pins.sh
#
# REQUIRE_PUBLISHED=1 fails when a pin is still "unpublished". Use it
# in release.sh and on version tags.

set -euo pipefail

REPO_ROOT=$(git rev-parse --show-toplevel)
cd "$REPO_ROOT"

DEPS_REPO="${EMPO_DEPS_REPO:-mateo-m/empo-deps}"
ANGLE_VERSION_FILE="$REPO_ROOT/ios/Dependencies/ANGLE/.version"
MKXP_VERSION_FILE="$REPO_ROOT/cores/mkxp/.version"
PSDK_VERSION_FILE="$REPO_ROOT/cores/psdk/.version"
MVMZ_VERSION_FILE="$REPO_ROOT/cores/mvmz/.version"
EASYRPG_VERSION_FILE="$REPO_ROOT/cores/easyrpg/.version"

die() {
    printf 'verify-empo-deps-pins: %s\n' "$1" >&2
    exit 1
}

require_gh() {
    command -v gh >/dev/null 2>&1 ||
        die "gh CLI is required (brew install gh && gh auth login)"
}

release_exists() {
    repo=$1
    tag=$2
    "$REPO_ROOT/scripts/gh-retry.sh" release view "$tag" --repo "$repo" >/dev/null 2>&1
}

asset_sha256() {
    repo=$1
    tag=$2
    asset=$3
    # GitHub's release API gives a sha256 digest for an asset. An asset
    # without one is downloaded and hashed. The gh 2.45 of Ubuntu 24.04
    # leaves the digest out of `gh release view --json`.
    digest=$("$REPO_ROOT/scripts/gh-retry.sh" api "repos/$repo/releases/tags/$tag" \
        --jq ".assets[] | select(.name == \"$asset\") | .digest") || return 1
    case "$digest" in
        sha256:*)
            printf '%s\n' "${digest#sha256:}"
            return 0
            ;;
    esac
    tmpdir=$(mktemp -d "${TMPDIR:-/tmp}/empo-deps-pin.XXXXXX")
    if ! "$REPO_ROOT/scripts/gh-retry.sh" release download "$tag" --repo "$repo" --pattern "$asset" \
        --dir "$tmpdir" --clobber >/dev/null 2>&1; then
        rm -rf "$tmpdir"
        return 1
    fi
    sha=$(shasum -a 256 "$tmpdir/$asset" | awk '{print $1}') || {
        rm -rf "$tmpdir"
        return 1
    }
    rm -rf "$tmpdir"
    printf '%s\n' "$sha"
}

verify_pin_file() {
    label=$1
    version_file=$2
    version_var=$3
    sha_var=$4
    asset_var=$5
    repo=$6

    [ -f "$version_file" ] || die "$label: missing $version_file"

    # shellcheck disable=SC1090
    . "$version_file"

    eval "version=\${$version_var:-}"
    eval "expected_sha=\${$sha_var:-}"
    eval "asset_name=\${$asset_var:-}"

    [ -n "$version" ] || die "$label: $version_var unset in $version_file"
    [ -n "$asset_name" ] || die "$label: $asset_var unset in $version_file"

    if [ "$version" = "unpublished" ]; then
        if [ "${REQUIRE_PUBLISHED:-0}" = "1" ]; then
            die "$label: $version_var=unpublished (publish to $repo first)"
        fi
        printf 'verify-empo-deps-pins: %s unpublished (skipped)\n' "$label"
        return 0
    fi

    require_gh
    release_exists "$repo" "$version" ||
        die "$label: release $repo@$version not found"

    if [ -n "$expected_sha" ]; then
        actual_sha=$(asset_sha256 "$repo" "$version" "$asset_name") ||
            die "$label: could not download $asset_name from $version"
        [ "$actual_sha" = "$expected_sha" ] ||
            die "$label: sha256 mismatch for $asset_name@$version"
    else
        printf 'verify-empo-deps-pins: warning: %s empty, release exists but checksum not verified\n' \
            "$sha_var" >&2
    fi

    printf 'verify-empo-deps-pins: %s OK (%s)\n' "$label" "$version"
}

verify_pin_file "ANGLE" "$ANGLE_VERSION_FILE" ANGLE_VERSION ANGLE_SHA256 ANGLE_ASSET "$DEPS_REPO"
verify_pin_file "mkxp-z core" "$MKXP_VERSION_FILE" MKXP_CORE_VERSION MKXP_CORE_SHA256 MKXP_CORE_ASSET mateo-m/mkxp-z-apple-mobile
verify_pin_file "PSDK core" "$PSDK_VERSION_FILE" PSDK_CORE_VERSION PSDK_CORE_SHA256 PSDK_CORE_ASSET mateo-m/psdk-apple-mobile
verify_pin_file "MV/MZ core" "$MVMZ_VERSION_FILE" MVMZ_CORE_VERSION MVMZ_CORE_SHA256 MVMZ_CORE_ASSET mateo-m/mvmz-apple-mobile
verify_pin_file "EasyRPG core" "$EASYRPG_VERSION_FILE" EASYRPG_CORE_VERSION EASYRPG_CORE_SHA256 EASYRPG_CORE_ASSET mateo-m/easyrpg-apple-mobile

printf 'verify-empo-deps-pins: all checks passed\n'
