#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-only
# Copyright (C) 2026 Mateo M. Additional terms apply: see ADDITIONAL-TERMS.md.

# Moves iOS app code to the sheets, the button style and the controls that
# a controller can reach, the forms that SwiftLint asks for:
#
#   .sheet(isPresented: / item:        ->  .empoSheet(
#   .fullScreenCover(isPresented:      ->  .empoFullScreenCover(
#   .buttonStyle(.plain)               ->  .buttonStyle(.empoPlain)
#   NavigationLink { / ("title") {     ->  EmpoNavigationLink
#   Slider(value:                      ->  EmpoSlider(value:
#   DisclosureGroup(title) {           ->  EmpoDisclosureGroup(title) {
#
# A picker, a context menu and a tap gesture need a change by hand,
# because their Empo versions take the options, a title or an action. So
# does a slider with a label or a trailing closure, because EmpoSlider has
# no label.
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
    s/\.buttonStyle\(\s*\.plain\s*\)/.buttonStyle(.empoPlain)/g,
    s/\bNavigationLink(?=\s*\{|\(\s*"(?:[^"\\]|\\.)*"\s*\)\s*\{)/EmpoNavigationLink/g,
    s/\bSlider(?=\(\s*value\s*:)(?=(\((?:"(?:[^"\\]|\\.)*"|\/\/[^\n]*|\/\*[\s\S]*?\*\/|(?!\blabel\s*:|\/[\/*])[^()"]|(?1))*+\))(?!(?:\s|\/\/[^\n]*|\/\*[\s\S]*?\*\/)*\{))/EmpoSlider/g,
    s/\bDisclosureGroup(?=\(\s*(?:\w+|"(?:[^"\\]|\\.)*")\s*\)\s*\{)/EmpoDisclosureGroup/g
'
