// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Mateo M. Additional terms apply: see ADDITIONAL-TERMS.md.

import SwiftUI

struct GameInfoView: View {
    let game: GameEntry
    @Environment(\.gameLibrary) private var library
    @Environment(\.hintStore) private var hintStore
    @Environment(\.appSettings) private var settings
    @Environment(\.dismiss) private var dismiss

    @State private var metadata: GameMetadata
    @State private var editingTitle: String
    @State private var diskSize: Int64?
    /// The core's rows for the Runtime section. Empty hides it.
    @State private var runtimeRows: [InfoRow] = []
    @State private var showArtworkPicker = false
    @State private var showBannerPicker = false
    @State private var isEditingTitle = false
    /// The controller keyboard edits the title.
    @State private var isTypingTitle = false
    @State private var titleScrollProgress: CGFloat = 0
    @State private var navBarBottomY: CGFloat = 0
    @State private var needsLibraryRefresh = false
    /// Bumped whenever a custom image is saved or removed. Custom
    /// media lives at fixed filenames ("artwork.jpg"/"banner.jpg"),
    /// so a replacement leaves every path unchanged. This token is
    /// the signal that makes image-loading tasks refire anyway.
    @State private var customImageRefreshToken = 0
    @FocusState private var isTitleFocused: Bool

    private let originalTitle: String
    private let madeWith: String?
    private let coreName: String?

    init(game: GameEntry, container: GameContainer) {
        self.game = game
        let meta = GameMetadata.load(from: container)
        _metadata = State(initialValue: meta)
        _editingTitle = State(initialValue: meta.customTitle ?? "")

        // Title shown when the user hasn't set a customTitle. For
        // JGP imports this is the manifest name. For plain
        // folder/zip imports it's the core's title. The label
        // under the text field (and the text-field placeholder)
        // both track this so resetting the custom title gives the
        // user back what the import originally showed, not the
        // raw Game.ini one which may be uglier.
        let core = GameCores.core(forGameAt: container.gameURL)
        self.originalTitle =
            meta.baseTitle
            ?? core?.defaultTitle(of: container)
            ?? String(localized: "Untitled game")
        self.madeWith = core?.madeWith(at: container.gameURL)
        self.coreName = core?.displayName
    }

    private var container: GameContainer? { game.container }

    /// Decoded off-main via the banner `.task` below. Keyed on the
    /// banner filename plus `customImageRefreshToken` so both a
    /// newly-set banner and an in-place replacement (the filename is
    /// the fixed "banner.jpg") reload it.
    @State private var bannerImage: UIImage?

    private var bannerTaskID: String {
        "\(metadata.customBannerFilename ?? "none")|\(customImageRefreshToken)"
    }

    /// Path to the artwork to render: user-set custom override
    /// first, then whatever the import pipeline resolved into
    /// `game.artworkPath` (extracted exec icon -> Graphics/Titles
    /// -> nil). Other library surfaces honor the same chain.
    /// Centralized here so `bannerBackground` and `artworkView`
    /// agree without duplicating the branch.
    private var resolvedArtworkPath: String? {
        guard let container else { return game.artworkPath }
        return metadata.customArtworkPath(in: container) ?? game.artworkPath
    }

    private var hasCustomArtwork: Bool {
        metadata.customArtworkFilename != nil
    }

    private var hasCustomBanner: Bool {
        metadata.customBannerFilename != nil
    }

    private var displayTitle: String {
        metadata.customTitle ?? originalTitle
    }

    var body: some View {
        NavigationStack {
            GeometryReader { geo in
                ScrollView {
                    VStack(spacing: 0) {
                        bannerHeader(insets: geo.safeAreaInsets)
                            .padding(.top, -geo.safeAreaInsets.top)
                            .padding(.leading, -geo.safeAreaInsets.leading)
                            .padding(.trailing, -geo.safeAreaInsets.trailing)

                        if hintStore.isVisible(.gameInfoCustomization) {
                            HintBanner(hint: .gameInfoCustomization)
                                .padding(.horizontal, Spacing._2xl)
                                .padding(.top, Spacing.xl)
                                .transition(.hintBanner)
                        }

                        GroupedSection("Details") {
                            if let madeWith, let coreName {
                                DetailRow("Made with") {
                                    Text(madeWith)
                                }

                                Divider().padding(.leading, Spacing.xl)

                                DetailRow("Game core") {
                                    Text(coreName)
                                        .multilineTextAlignment(.trailing)
                                }

                                Divider().padding(.leading, Spacing.xl)
                            }

                            DetailRow("Date added") {
                                if let date = metadata.dateAdded {
                                    Text(Self.dateFormatter.string(from: date))
                                } else {
                                    Text("Unknown")
                                }
                            }

                            Divider().padding(.leading, Spacing.xl)

                            DetailRow("Last played") {
                                if let date = metadata.lastPlayed {
                                    Text(
                                        Self.relativeDateFormatter.localizedString(
                                            for: date, relativeTo: Date()))
                                } else {
                                    Text("Never")
                                }
                            }

                            if let time = metadata.totalPlayTime, time > 0 {
                                Divider().padding(.leading, Spacing.xl)

                                DetailRow("Play time") {
                                    Text(GameMetadata.formatPlayTime(metadata.totalPlayTime))
                                }
                            }

                            Divider().padding(.leading, Spacing.xl)

                            DetailRow("Size on disk") {
                                if let size = diskSize {
                                    Text(GameMetadata.formatDiskSize(size))
                                } else {
                                    ProgressView()
                                }
                            }

                            Divider().padding(.leading, Spacing.xl)

                            DetailRow("Folder name") {
                                Text(game.id)
                                    .font(.caption.monospaced())
                                    .lineLimit(1)
                                    .truncationMode(.middle)
                                    .textSelection(.enabled)
                            }
                        }

                        // Gated on debugLogs because casual users
                        // shouldn't see internal version numbers.
                        if settings.debugLogs, !runtimeRows.isEmpty {
                            GroupedSection("Runtime") {
                                ForEach(runtimeRows) { row in
                                    DetailRow(Text(row.label)) {
                                        if let value = row.value {
                                            Text(value).font(.body.monospaced())
                                        } else {
                                            Text("Unknown")
                                                .foregroundStyle(.secondary)
                                        }
                                    }
                                    if row.id != runtimeRows.last?.id {
                                        Divider().padding(.leading, Spacing.xl)
                                    }
                                }
                            }
                        }

                        GroupedSection {
                            Button {
                                openInFiles()
                            } label: {
                                Label("Open in Files", systemImage: "folder")
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .padding(.horizontal, Spacing.xl)
                                    .padding(.vertical, Spacing.lg)
                            }

                            if let container,
                                let report = GameReport.latest(gameTitle: displayTitle, in: container)
                            {
                                Divider().padding(.leading, Spacing.xl)

                                ShareLink(
                                    item: report,
                                    preview: SharePreview("\(AppInfo.name) report for \(report.gameTitle)")
                                ) {
                                    Label("Share report", systemImage: "square.and.arrow.up")
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                        .padding(.horizontal, Spacing.xl)
                                        .padding(.vertical, Spacing.lg)
                                }
                            }
                        }
                    }
                    .padding(.bottom, Spacing._2xl)
                }
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(.hidden, for: .navigationBar)
            .animation(Motion.snappy, value: titleScrollProgress > 0.5)
            .sheetToolbar {
                VStack(spacing: 0) {
                    // Title slides in: frame height grows to push subtitle down,
                    // opacity fades in so no visible clipping needed.
                    Text(displayTitle)
                        .font(.headline)
                        .lineLimit(1)
                        .frame(height: 20 * titleScrollProgress, alignment: .bottom)
                        .opacity(titleScrollProgress)

                    // Subtitle cross-fades between headline and caption sizes.
                    // Font changes aren't animatable, so both are overlaid.
                    ZStack {
                        Text("Info")
                            .font(.headline)
                            .opacity(1 - titleScrollProgress)
                            .blur(radius: titleScrollProgress * 4)

                        Text("Info")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .opacity(titleScrollProgress)
                    }
                }
                .animation(Motion.standard, value: titleScrollProgress)
                .onGeometryChange(for: CGFloat.self) { proxy in
                    proxy.frame(in: .global).maxY
                } action: { newValue in
                    navBarBottomY = newValue
                }
            } done: {
                dismiss()
            }
            .imageSourcePicker(
                isPresented: $showArtworkPicker,
                title: LocalizedStringResource(
                    "Artwork", comment: "Title of the sheet that changes the game's cover image"),
                hasExisting: hasCustomArtwork,
                onImageSelected: { saveImage($0, as: .artwork) },
                onRemove: { removeImage(.artwork) }
            )
            .imageSourcePicker(
                isPresented: $showBannerPicker,
                title: LocalizedStringResource(
                    "Banner",
                    comment: "Title of the sheet that changes the wide image at the top of the game's page"),
                hasExisting: hasCustomBanner,
                onImageSelected: { saveImage($0, as: .banner) },
                onRemove: { removeImage(.banner) }
            )
            .onAppear {
                if let container {
                    metadata = GameMetadata.load(from: container)
                }
            }
            .task(id: bannerTaskID) {
                guard let container,
                    let path = metadata.customBannerPath(in: container)
                else {
                    bannerImage = nil
                    return
                }
                // thumbnail() awaits a detached task that survives
                // task cancellation. Without the guard, a cancelled
                // run resumes late and overwrites the newer task's
                // result - removing a banner could resurrect it.
                let image = await ImageCache.shared.thumbnail(
                    for: path, maxPixelSize: ImageCache.PixelBudget.hero)
                if Task.isCancelled { return }
                bannerImage = image
            }
            .task {
                if let container {
                    // Disk size of the entire container (Game/ +
                    // EmpoState/ + Logs/ + Metadata/). This is what
                    // users expect to see when they ask "how big is
                    // this game on my device". Game/ dominates by far
                    // (tens of MB to GB), so the rest is rounding.
                    diskSize = await GameMetadata.diskSize(for: container.url)
                }
            }
            .task {
                guard let container, settings.debugLogs,
                    let core = GameCores.core(forGameAt: container.gameURL)
                else { return }
                runtimeRows = await core.infoRows(for: container)
            }
            .onDisappear {
                finishEditingTitle()
                if needsLibraryRefresh {
                    library.refreshGameEntry(id: game.id)
                }
            }
        }
        // One surface for the whole sheet, stretch region included.
        // A content-only background shows a second tone on pull-up.
        .presentationBackground(Color(.systemGroupedBackground))
        .onKeyPress(.escape) {
            if isEditingTitle {
                finishEditingTitle()
                return .handled
            }
            return .ignored
        }
        .tint(.brand)
    }

    private let bannerHeight: CGFloat = 260

    private func bannerHeader(insets: EdgeInsets) -> some View {
        ZStack(alignment: .bottomLeading) {
            bannerBackground
                .contentShape(Rectangle())
                // The clear view below takes the controller's focus.
                // swiftlint:disable:next controller_focus_control
                .onTapGesture {
                    if isEditingTitle { finishEditingTitle() } else { showBannerPicker = true }
                }
                .accessibilityAddTraits(.isButton)
                .accessibilityLabel("Change banner image")
                .mask(
                    LinearGradient(
                        stops: [
                            .init(color: .black, location: 0),
                            .init(color: .black, location: 0.4),
                            .init(color: .clear, location: 1.0),
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )

            // The ring goes in the free part of the banner, clear of the bar
            // and the artwork.
            Color.clear
                .allowsHitTesting(false)
                .controllerFocusable { showBannerPicker = true }
                .padding(.leading, Spacing._2xl + insets.leading)
                .padding(.trailing, Spacing._2xl + insets.trailing)
                .padding(.top, 72)
                .padding(.bottom, AppSize.infoArtwork + Spacing._2xl * 2)

            HStack(spacing: Spacing.lg) {
                Button {
                    if isEditingTitle { finishEditingTitle() } else { showArtworkPicker = true }
                } label: {
                    artworkView
                        .elevatedShadow()
                        .contentShape(Rectangle())
                }
                .buttonStyle(.empoPlain)
                .accessibilityLabel("Change game artwork")

                if isEditingTitle {
                    TextField(originalTitle, text: $editingTitle)
                        .font(.title2.weight(.bold))
                        .focused($isTitleFocused)
                        .onSubmit { finishEditingTitle() }
                        .onChange(of: isTitleFocused) { _, focused in
                            if !focused { finishEditingTitle() }
                        }
                        .onAppear { isTitleFocused = true }
                        // A controller types on a keyboard of its own, which
                        // the button below opens.
                        .onChange(of: ControllerFocus.shared.isActive) { _, isActive in
                            if isActive { finishEditingTitle() }
                        }
                } else {
                    Button {
                        editingTitle = metadata.customTitle ?? ""
                        if ControllerFocus.shared.isActive {
                            isTypingTitle = true
                        } else {
                            isEditingTitle = true
                        }
                    } label: {
                        VStack(alignment: .leading, spacing: Spacing.xxs) {
                            Text(displayTitle)
                                .font(.title2.weight(.bold))
                                .lineLimit(1)
                            if metadata.customTitle != nil {
                                Text(originalTitle)
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                            }
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.empoPlain)
                    .accessibilityLabel("Edit game title")
                    .controllerKeyboard(
                        "Edit game title", isPresented: $isTypingTitle, text: $editingTitle, kind: .name,
                        onDismiss: saveTitle)
                }

                Spacer(minLength: 0)
            }
            .padding(.leading, Spacing._2xl + insets.leading)
            .padding(.trailing, Spacing._2xl + insets.trailing)
            .padding(.bottom, Spacing._2xl)
            .contentShape(Rectangle())
            .background(
                GeometryReader { geo in
                    Color.clear.onChange(of: geo.frame(in: .global).minY) { _, globalY in
                        // Start the animation when the title overlay reaches
                        // the nav bar bottom edge (measured dynamically).
                        guard navBarBottomY > 0 else { return }
                        let transitionRange: CGFloat = 40
                        let progress = max(0, min(1, (navBarBottomY - globalY) / transitionRange))
                        titleScrollProgress = progress
                    }
                }
            )
        }
        .frame(height: bannerHeight)
        .clipped()
    }

    @ViewBuilder
    private var bannerBackground: some View {
        if let banner = bannerImage {
            Image(uiImage: banner)
                .resizable()
                .aspectRatio(contentMode: .fill)
                .frame(height: bannerHeight)
        } else {
            // No banner: fall through to the unified placeholder
            // (gradient + Empo mark). The artwork path
            // used to back-fill here, but the design rule is that
            // banner == loading-view backdrop, only larger / not
            // blurred, so the two surfaces stay visually
            // consistent. Banner-less games show the placeholder
            // here AND on the loading view (where it gets blurred
            // and darkened). Artwork here would produce two
            // different visuals for the same game.
            GameArtworkView(
                artworkPath: nil,
                placeholderIconSize: 64,
                shimmer: false
            )
            // Puts the mark between the bar and the artwork.
            .frame(height: bannerHeight + Spacing._4xl)
            .frame(height: bannerHeight, alignment: .bottom)
        }
    }

    /// Foreground artwork tile that floats over the banner. Routed
    /// through `GameArtworkView` so the placeholder matches the
    /// rest of the library (gradient + Empo mark), and
    /// custom artwork picks up the same icon-composite handling
    /// that grid/list cards already use for transparent PE icons.
    private var artworkView: some View {
        GameArtworkView(
            artworkPath: resolvedArtworkPath,
            placeholderIconSize: 32,
            size: AppSize.infoArtwork,
            cornerRadius: Radius.md,
            shimmer: false,
            reloadToken: customImageRefreshToken
        )
    }

    private static let dateFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateStyle = .medium
        f.timeStyle = .none
        return f
    }()

    private static let relativeDateFormatter: RelativeDateTimeFormatter = {
        let f = RelativeDateTimeFormatter()
        f.unitsStyle = .full
        return f
    }()

    private func finishEditingTitle() {
        guard isEditingTitle else { return }
        isEditingTitle = false
        saveTitle()
    }

    private func saveTitle() {
        guard let container else { return }
        metadata = GameMetadata.saveCustomTitle(editingTitle, in: container)
        needsLibraryRefresh = true
    }

    private func saveImage(_ image: UIImage, as kind: GameMetadata.CustomImage) {
        guard let container, let updated = GameMetadata.saveCustomImage(image, as: kind, in: container) else {
            return
        }
        metadata = updated
        didChangeImage()
    }

    private func removeImage(_ kind: GameMetadata.CustomImage) {
        guard let container else { return }
        metadata = GameMetadata.removeCustomImage(kind, in: container)
        didChangeImage()
    }

    private func didChangeImage() {
        // The media file lives at a fixed name, so a replacement
        // changes no model field and `refreshGameEntry`'s guarded
        // apply() notifies nobody. The revision bump is the explicit
        // signal that refires the card/hero artwork load tasks.
        game.artworkRevision += 1
        customImageRefreshToken += 1
        needsLibraryRefresh = true
    }

    private func openInFiles() {
        if let url = DataDirectory.filesAppURL(for: game.path) {
            UIApplication.shared.open(url)
        }
    }
}

private struct GroupedSection<Content: View>: View {
    let header: LocalizedStringResource?
    @ViewBuilder let content: Content

    init(_ header: LocalizedStringResource? = nil, @ViewBuilder content: () -> Content) {
        self.header = header
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let header {
                Text(header)
                    .font(.body.bold())
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, Spacing._2xl + Spacing.xl)
                    .padding(.bottom, Spacing.md)
            }

            VStack(spacing: 0) {
                content
            }
            .background(Color(.secondarySystemGroupedBackground), in: .rect(cornerRadius: Radius.xl))
            .controllerFocusCard(cornerRadius: Radius.xl)
            .padding(.horizontal, Spacing._2xl)
        }
        .padding(.top, Spacing._2xl)
    }
}

private struct DetailRow<Content: View>: View {
    let label: Text
    @ViewBuilder let value: Content

    init(_ label: Text, @ViewBuilder value: () -> Content) {
        self.label = label
        self.value = value()
    }

    init(_ label: LocalizedStringResource, @ViewBuilder value: () -> Content) {
        self.init(Text(label), value: value)
    }

    var body: some View {
        HStack {
            label
            Spacer()
            value
                .foregroundStyle(.secondary)
        }
        .padding(.horizontal, Spacing.xl)
        .padding(.vertical, Spacing.lg)
    }
}
