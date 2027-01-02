import GameProbe
import SwiftUI

/// One package file Files handed to Empo.
struct PickedPackage: Identifiable, Equatable {
    let url: URL
    var id: String { url.absoluteString }
}

/// Where a ZIP that Files opened waits for the import of SPEC 12.6.
///
/// Empo registers ZIP import, so "Open in Empo" on a package starts
/// the same flow the Import backup button starts. A ZIP that carries
/// no Empo manifest fails the check and says so.
@MainActor
@Observable
final class PackageInbox {

    static let shared = PackageInbox()

    private init() {}

    var pending: PickedPackage?

    /// Takes the URL where it names a ZIP file, and answers whether
    /// it took it.
    func accept(_ url: URL) -> Bool {
        guard url.pathExtension.lowercased() == "zip" else { return false }
        pending = PickedPackage(url: url)
        return true
    }
}

/// Shows the import sheet for a package Files opened.
struct PackageImportPresentation: ViewModifier {

    let prompts: LaunchPrompts
    /// False while the splash is up. The sheet waits for it.
    var active: Bool = true
    @State private var inbox = PackageInbox.shared

    private var pending: Binding<PickedPackage?> {
        Binding(
            get: { active && prompts.showing == .packageImport ? inbox.pending : nil },
            set: { inbox.pending = $0 })
    }

    func body(content: Content) -> some View {
        content
            .onChange(of: inbox.pending, initial: true) { _, picked in
                if picked != nil { prompts.wait(.packageImport) }
            }
            .empoSheet(item: pending, onDismiss: dismissed) { picked in
                // Import is closed while a game runs, per 7.6.
                if PackageDoors.opens(gameIsPlaying: BackupDeviceConditions.isSessionLive) {
                    PackageImportSheet(picked: picked.url)
                } else {
                    PackageDoorClosedSheet()
                }
            }
    }

    /// A package Files opened while the sheet was up swaps the sheet,
    /// and this still runs for the old one.
    private func dismissed() {
        prompts.done(.packageImport)
        if inbox.pending != nil { prompts.wait(.packageImport) }
    }
}

/// What both doors of 12.5 say while a game runs, per 7.6.
struct PackageDoorClosedSheet: View {

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        StandardSheet(
            title: "Import backup",
            barAction: SheetBarAction("Done") { dismiss() }
        ) {
            SheetBodyText(
                PackageDoors.line(gameName: EngineSessionCoordinator.shared.openGameName)
                    ?? String(localized: "Close the game to import a backup."))
        }
    }
}
