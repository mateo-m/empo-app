// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Mateo M. Additional terms apply: see ADDITIONAL-TERMS.md.

enum GitInfo {
    static let commit = String(cString: EmpoGitCommit)
    /// "commit: <id>", with " (dirty)" for a build of uncommitted changes.
    /// scripts/audit-ipa.sh reads it from the binary.
    static let commitLine = String(cString: EmpoGitCommitLine)
    static let dirty = EmpoGitDirty
    static let branch = String(cString: EmpoGitBranch)
    static let defaultBranch = String(cString: EmpoGitDefaultBranch)
    static let issuesURL = String(cString: EmpoGitIssuesURL)
}
