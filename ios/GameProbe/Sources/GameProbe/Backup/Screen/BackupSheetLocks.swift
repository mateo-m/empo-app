import Foundation

/// What the Backup sheet of SPEC 13.17 lets the user touch.
public struct BackupSheetLocks: Equatable, Sendable {

    /// "Back up now" reads Pause instead, because a run for this
    /// game is in flight.
    public var backUpNowIsPause: Bool
    public var canBackUpNow: Bool
    public var canRestore: Bool
    public var canExport: Bool
    public var canDeleteLeftovers: Bool
    public var canChangeMode: Bool
    /// The save-file editor stays readable in every case. This is
    /// whether it also writes.
    public var canEditSaveFiles: Bool
    /// The one line that names why, or `nil` where nothing locks.
    public var footer: String?

    public init(
        backUpNowIsPause: Bool = false,
        canBackUpNow: Bool = true,
        canRestore: Bool = true,
        canExport: Bool = true,
        canDeleteLeftovers: Bool = true,
        canChangeMode: Bool = true,
        canEditSaveFiles: Bool = true,
        footer: String? = nil
    ) {
        self.backUpNowIsPause = backUpNowIsPause
        self.canBackUpNow = canBackUpNow
        self.canRestore = canRestore
        self.canExport = canExport
        self.canDeleteLeftovers = canDeleteLeftovers
        self.canChangeMode = canChangeMode
        self.canEditSaveFiles = canEditSaveFiles
        self.footer = footer
    }
}

/// Why a run would skip the game, so "Back up now" would do nothing.
public enum BackupSheetHold: Equatable, Sendable {
    /// Every location is paused, needs Empo Plus, or does not open.
    case noLocation
    /// The game is big, and the ask of 3.5 has no answer.
    case modeNotChosen
}

/// The lock rules of SPEC 13.17.
///
/// One rule covers both cases: anything that writes the game
/// container waits.
public enum BackupSheetLockRules {

    public static let runInFlightLine = screenText("A backup of this game is running.")

    public static let noLocationLine = screenText(
        "None of your locations can back up right now. Check them in Backups, in Empo's settings.")
    public static let modeNotChosenLine = screenText("Choose what gets backed up first.")

    public static func gameIsOpenLine(_ gameName: String) -> String {
        screenText("Close %@ to use these.", gameName)
    }

    /// `openGameName` is the game the player is in, whether it plays
    /// or sits paused in the library. The hard stop of 7.6 treats
    /// both the same way.
    public static func locks(
        runInFlight: Bool, openGameName: String?, hold: BackupSheetHold? = nil
    ) -> BackupSheetLocks {
        if let openGameName {
            // The mode row and the editor write only
            // `EmpoState/backup.json` and take effect on the next
            // run, so they stay editable.
            return BackupSheetLocks(
                canBackUpNow: false,
                canRestore: false,
                canExport: false,
                canDeleteLeftovers: false,
                footer: gameIsOpenLine(openGameName))
        }
        guard runInFlight else {
            switch hold {
            case .noLocation: return BackupSheetLocks(canBackUpNow: false, footer: noLocationLine)
            case .modeNotChosen: return BackupSheetLocks(canBackUpNow: false, footer: modeNotChosenLine)
            case nil: return BackupSheetLocks()
            }
        }
        // Restoring into a tree whose snapshot is mid-upload would
        // ship a half-restored game.
        return BackupSheetLocks(
            backUpNowIsPause: true,
            canRestore: false,
            canChangeMode: false,
            canEditSaveFiles: false,
            footer: runInFlightLine)
    }
}
