// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Mateo M. Additional terms apply: see ADDITIONAL-TERMS.md.

// The commit of this build. The "Generate Git Info" build phase writes
// the values to GitInfo.generated.c. Swift code reads them from GitInfo.

#ifndef EMPO_GIT_INFO_H
#define EMPO_GIT_INFO_H

#include <stdbool.h>

extern const char *_Nonnull const EmpoGitCommit;
extern const char *_Nonnull const EmpoGitCommitLine;
extern const bool EmpoGitDirty;
extern const char *_Nonnull const EmpoGitBranch;
extern const char *_Nonnull const EmpoGitDefaultBranch;
extern const char *_Nonnull const EmpoGitIssuesURL;

#endif
