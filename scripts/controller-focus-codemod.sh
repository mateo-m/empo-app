#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-only
# Copyright (C) 2026 Mateo M. Additional terms apply: see ADDITIONAL-TERMS.md.

# Moves iOS app code to the sheets and the button style that a controller
# can reach, the forms that SwiftLint asks for:
#
#   .sheet(isPresented: / item:        ->  .empoSheet(
#   .fullScreenCover(isPresented:      ->  .empoFullScreenCover(
#   .buttonStyle(.plain)               ->  .buttonStyle(.empoPlain)
#
# The Design folder holds the wrappers, so the script skips it, also when
# you name one of its files. A second run changes nothing.
#
# Usage: scripts/controller-focus-codemod.sh [file...]
# File paths start at the repo root. With no file, it edits every tracked
# Swift file in ios/Empo/src.
set -euo pipefail

cd "$(dirname "$0")/.."

[[ $# -gt 0 ]] || set -- 'ios/Empo/src/*.swift'
FILES=$(git ls-files -- "$@" | grep -v '^ios/Empo/src/Design/' || true)
[[ -n $FILES ]] || exit 0

# $1, $2 and $3 are Perl capture groups, not shell variables.
# shellcheck disable=SC2016
printf '%s\n' "$FILES" | xargs perl -0pi -e '
    s/\.sheet\((\s*)(isPresented|item)(\s*):/.empoSheet($1$2$3:/g,
    s/\.fullScreenCover\((\s*)isPresented(\s*):/.empoFullScreenCover($1isPresented$2:/g,
    s/\.buttonStyle\(\s*\.plain\s*\)/.buttonStyle(.empoPlain)/g
'
