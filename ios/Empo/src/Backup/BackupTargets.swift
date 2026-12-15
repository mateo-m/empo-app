import Foundation
import GameProbe

/// The configured backup targets of SPEC 8.8, and the provider each
/// one opens.
///
/// `TargetDescriptorFile` in GameProbe holds the file and its shape.
/// This file answers the one question only iOS can: which provider a
/// descriptor opens right now. Today that is iCloud Drive, Dropbox,
/// Google Drive, the S3-compatible services, and WebDAV.
@MainActor
enum BackupTargets {

    /// A damaged file throws. A caller that read it as "no targets"
    /// and wrote the list back would delete every target.
    static func read() throws -> [TargetDescriptor] {
        guard let data = try SettingsFile.data(at: BackupRoot.layout.targetsFile) else { return [] }
        return try TargetDescriptorFile.decode(json: data).targets
    }

    /// For the readers that only show or skip targets. They see no
    /// target when the file is damaged, and nothing writes.
    static func load() -> [TargetDescriptor] {
        do {
            return try read()
        } catch {
            BackupLog.line("BackupTargets", "targets.json was not read: \(error)")
            return []
        }
    }

    /// A list that only fails to open stays, because its locations may
    /// still be good.
    static func setAsideTheDamagedFile() throws {
        do {
            _ = try read()
            return
        } catch is DecodingError {}
        try BackupRoot.setAside(BackupRoot.layout.targetsFile)
        BackupBadges.shared.invalidate()
    }

    /// Restores use `load()`, so they still read from every target.
    static func writable() -> [TargetDescriptor] {
        let hasPlus = EmpoPlus.shared.hasPlus
        return load().filter { !$0.isPaused && (hasPlus || !$0.provider.needsPlus) }
    }

    /// Changes the targets on the file and not on a copy.
    ///
    /// A sync pass runs for seconds, and the user adds or pauses a
    /// target in the middle of one. A caller that read the list
    /// before the pass and wrote it back after would put the old
    /// list back, so every change reads the file again first.
    static func update(_ change: (inout [TargetDescriptor]) -> Void) throws {
        let stored = try read()
        var targets = stored
        change(&targets)
        guard targets != stored else { return }
        try TargetDescriptorFile(targets: targets)
            .write(applicationSupport: BackupRoot.layout.applicationSupport)
        BackupBadges.shared.invalidate()
    }

    /// Adds one target, or replaces the one that carries its id.
    ///
    /// A location added again still holds the snapshots of this device,
    /// and the snapshot list starts without them.
    static func add(_ target: TargetDescriptor) throws {
        try BackupLedgerRebuild.mark([target.id])
        try update { targets in
            if let at = targets.firstIndex(where: { $0.id == target.id }) {
                targets[at] = target
            } else {
                targets.append(target)
            }
        }
        do {
            try SyncStore.update { $0.keep(targetId: target.id) }
        } catch {
            // The target is saved. Only sync stays stopped while its settings do not read.
            BackupLog.line(
                "BackupTargets", "the sync settings do not read, so \(target.id) is not kept for sync")
        }
        SyncJoin.startAGroup()
    }

    /// The provider a descriptor opens, or `nil` where this build
    /// cannot open it.
    ///
    /// A nil answer is not a failure. iCloud Drive answers nil while
    /// its runtime gate is closed, per 9.1, and the target keeps its
    /// row.
    static func provider(for target: TargetDescriptor) async -> (any BackupProvider)? {
        switch target.provider {
        case .iCloudDrive:
            return await ICloudDriveGate.shared.target()
        case .dropbox:
            return DropboxGate.shared.target(for: target)
        case .googleDrive:
            return GoogleDriveGate.shared.target(for: target)
        case .s3:
            return S3Gate.shared.target(for: target)
        case .webdav:
            return WebDAVGate.shared.target(for: target)
        }
    }

    /// Drops the provider and the connection this process holds for a
    /// target, so nothing opens it with a secret that went.
    static func forget(targetId: String) {
        DropboxGate.shared.forget(targetId: targetId)
        GoogleDriveGate.shared.forget(targetId: targetId)
        S3Gate.shared.forget(targetId: targetId)
        WebDAVGate.shared.forget(targetId: targetId)
    }

    /// The size threshold of every configured target, which the ask
    /// of 3.5 reads.
    static func thresholds() -> [BackupTargetThreshold] {
        load().map {
            BackupTargetThreshold(
                targetId: $0.id, displayName: $0.label, overrideBytes: $0.sizeThresholdBytes)
        }
    }

    // MARK: - The add flow

    /// Runs the permission check of 8.7 against a provider, then adds
    /// the target when the check allows it.
    static func addAfterPermissionCheck(
        _ target: TargetDescriptor, provider: some BackupProvider
    ) async throws -> PermissionCheckResult {
        let result = await PermissionCheck.run(
            on: provider,
            probePath: PermissionCheck.makeProbePath(root: target.root),
            scratchDirectory: BackupRoot.layout.staging)
        guard result.allowsAdd else { return result }
        // WebDAV answers the space query on some servers and
        // not on others, so the check that just ran is what sets
        // `canQueryQuota` for this target, per 8.3 and 9.7.
        if target.provider == .webdav {
            WebDAVGate.shared.rememberTheSpaceQuery(result.canQueryQuota, targetId: target.id)
        }
        try add(target)
        return result
    }

    /// Locations added before Empo kept the account id take it once.
    static func readTheMissingAccounts() async {
        for target in load() where target.accountId == nil && !target.isPlaceholder {
            guard !BackupTargetAdd.signingInAgain.contains(target.id),
                let reader = await provider(for: target) as? any AccountReading,
                let account = await reader.account(onAnyNetwork: false),
                !BackupTargetAdd.signingInAgain.contains(target.id)
            else { continue }
            do {
                try update { targets in
                    // A sign-in can save its account during the request.
                    guard let index = targets.firstIndex(where: { $0.id == target.id }),
                        targets[index].accountId == nil
                    else { return }
                    targets[index].take(account)
                }
            } catch {
                BackupLog.line("BackupTargets", "The account of \(target.label) was not saved: \(error)")
            }
        }
    }
}
