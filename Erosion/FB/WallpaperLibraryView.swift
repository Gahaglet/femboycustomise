//
//  WallpaperLibraryView.swift
//  femboycustomise
//
//  The .tendies shelf. Import, preview, select, apply.
//

import SwiftUI
import UniformTypeIdentifiers

struct WallpaperLibraryView: View {
    @EnvironmentObject private var mgr: ErosionManager
    @AppStorage("pbContainerHash") private var pbContainerHash = ""

    @State private var items: [TendiesObject] = []
    @State private var showImporter = false
    @State private var showResetConfirm = false
    @State private var isWorking = false

    private let columns = [
        GridItem(.flexible(), spacing: 12),
        GridItem(.flexible(), spacing: 12)
    ]

    private var selected: [TendiesObject] {
        items.filter(\.isOn)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    header

                    if items.isEmpty {
                        emptyState
                    } else {
                        LazyVGrid(columns: columns, spacing: 12) {
                            ForEach(items) { item in
                                wallpaperCard(item)
                            }
                        }
                    }

                    if pbContainerHash.isEmpty {
                        hashWarning
                    }
                }
                .padding(16)
            }
            .background(FBTheme.background)
            .navigationTitle("wallpapers")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        Button {
                            showImporter = true
                        } label: {
                            Label("Import .tendies", systemImage: "square.and.arrow.down")
                        }
                        Divider()
                        Button {
                            openApp(withBID: SysBID.poster)
                        } label: {
                            Label("Open PosterBoard", systemImage: "arrow.up.right.square")
                        }
                        Button(role: .destructive) {
                            showResetConfirm = true
                        } label: {
                            Label("Reset applied wallpapers", systemImage: "trash")
                        }
                    } label: {
                        Image(systemName: "ellipsis.circle.fill")
                            .foregroundStyle(FBTheme.accentSoft)
                    }
                }
            }
            .safeAreaInset(edge: .bottom) {
                applyBar
            }
            .fileImporter(isPresented: $showImporter, allowedContentTypes: [.item], allowsMultipleSelection: false) { result in
                handleImport(result)
            }
            .confirmationDialog("reset every applied wallpaper?", isPresented: $showResetConfirm, titleVisibility: .visible) {
                Button("reset wallpapers", role: .destructive) {
                    let ok = PosterBoardService.shared.resetWallpapers()
                    Alertinator.shared.alert(
                        title: ok ? "wallpapers reset" : "reset failed",
                        body: ok
                            ? "open PosterBoard once to let the system rebuild its collection."
                            : "the PosterBoard container could not be cleared. fetch the container again and retry."
                    )
                }
                Button("cancel", role: .cancel) {}
            } message: {
                Text("this removes imported descriptors from PosterBoard. your files stay in the app.")
            }
            .onAppear {
                reload()
                if pbContainerHash.isEmpty && !mgr.isFetching {
                    fetchHash()
                }
            }
        }
    }

    private var header: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text("tendies")
                    .font(.system(size: 26, weight: .black, design: .rounded))
                    .foregroundStyle(FBTheme.cream)
                Text("\(items.count) imported · \(selected.count) selected")
                    .font(.system(size: 11, weight: .semibold, design: .monospaced))
                    .foregroundStyle(FBTheme.accentSoft)
            }
            Spacer()
            FBHeart()
                .font(.title2)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var emptyState: some View {
        VStack(spacing: 14) {
            ASCIIArtView()
                .frame(maxWidth: 260)
                .padding(.top, 8)
            Text("no tendies yet")
                .font(.system(size: 20, weight: .black, design: .rounded))
                .foregroundStyle(FBTheme.cream)
            Text("import a .tendies pack. each pack can hold several wallpapers, and the studio can build new ones from photos, particles, or a CAPlayground project.")
                .font(.system(size: 13, weight: .medium, design: .rounded))
                .foregroundStyle(FBTheme.muted)
                .multilineTextAlignment(.center)

            Button {
                showImporter = true
            } label: {
                ButtonLabel("Import .tendies", symbol: "square.and.arrow.down")
                    .font(.system(size: 14, weight: .heavy, design: .rounded))
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.plain)
            .padding(.vertical, 13)
            .background(FBTheme.gradient, in: Capsule())
            .foregroundStyle(FBTheme.bg)
            .padding(.horizontal, 20)
        }
        .fbCard(padding: 20, radius: 28)
    }

    private var hashWarning: some View {
        HStack(spacing: 11) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(.orange)
            VStack(alignment: .leading, spacing: 2) {
                Text("PosterBoard is not connected")
                    .font(.system(size: 13, weight: .bold, design: .rounded))
                    .foregroundStyle(FBTheme.cream)
                Text("fetch containers on the home screen, then come back.")
                    .font(.system(size: 11, weight: .medium, design: .rounded))
                    .foregroundStyle(FBTheme.muted)
            }
            Spacer()
            Button("fetch") {
                fetchHash()
            }
            .font(.system(size: 12, weight: .heavy, design: .rounded))
            .foregroundStyle(FBTheme.accent)
            .disabled(mgr.isFetching)
        }
        .fbCard(padding: 13, radius: 20)
    }

    private var applyBar: some View {
        VStack(spacing: 7) {
            if !selected.isEmpty {
                Text("\(selected.flatMap(\.descrNames).count) descriptor(s) selected")
                    .font(.system(size: 10, weight: .semibold, design: .monospaced))
                    .foregroundStyle(FBTheme.accentSoft)
            }

            Button {
                apply()
            } label: {
                ButtonLabel(
                    isWorking ? "applying..." : "apply \(selected.isEmpty ? "wallpapers" : "\(selected.count) pack\(selected.count == 1 ? "" : "s")")",
                    symbol: isWorking ? "showMeProgressPlease" : "heart.fill"
                )
                .font(.system(size: 15, weight: .black, design: .rounded))
                .frame(maxWidth: .infinity)
            }
            .buttonStyle(.plain)
            .padding(.vertical, 14)
            .background(selected.isEmpty ? AnyShapeStyle(FBTheme.card) : AnyShapeStyle(FBTheme.gradient), in: Capsule())
            .foregroundStyle(selected.isEmpty ? FBTheme.muted : FBTheme.bg)
            .disabled(selected.isEmpty || isWorking)
        }
        .padding(.horizontal, 16)
        .padding(.top, 10)
        .padding(.bottom, 8)
        .background(.ultraThinMaterial)
    }

    private func wallpaperCard(_ item: TendiesObject) -> some View {
        Button {
            toggle(item)
        } label: {
            VStack(alignment: .leading, spacing: 8) {
                ZStack(alignment: .topTrailing) {
                    Group {
                        if let image = TendiesPreviewCache.shared.image(for: item) {
                            Image(uiImage: image)
                                .resizable()
                                .scaledToFill()
                        } else {
                            RoundedRectangle(cornerRadius: 20)
                                .fill(FBTheme.gradient)
                                .overlay {
                                    Image(systemName: "photo.stack")
                                        .font(.largeTitle)
                                        .foregroundStyle(FBTheme.bg.opacity(0.7))
                                }
                        }
                    }
                    .frame(height: 215)
                    .frame(maxWidth: .infinity)
                    .clipped()
                    .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))

                    if item.isOn {
                        ZStack {
                            Circle()
                                .fill(FBTheme.accent)
                                .frame(width: 30, height: 30)
                            Image(systemName: "heart.fill")
                                .font(.system(size: 13, weight: .black))
                                .foregroundStyle(FBTheme.bg)
                        }
                        .padding(9)
                    } else if item.targetDescr == .mercury {
                        Text("M")
                            .font(.system(size: 11, weight: .black, design: .rounded))
                            .foregroundStyle(FBTheme.bg)
                            .frame(width: 25, height: 25)
                            .background(FBTheme.accentSoft, in: Circle())
                            .padding(10)
                    }
                }

                VStack(alignment: .leading, spacing: 2) {
                    Text(item.name)
                        .font(.system(size: 13, weight: .black, design: .rounded))
                        .foregroundStyle(FBTheme.cream)
                        .lineLimit(1)
                    Text("\(item.descrNames.count) wallpaper\(item.descrNames.count == 1 ? "" : "s")")
                        .font(.system(size: 10, weight: .medium, design: .monospaced))
                        .foregroundStyle(FBTheme.muted)
                }
                .padding(.horizontal, 3)
            }
            .padding(7)
            .background(FBTheme.card.opacity(item.isOn ? 0.95 : 0.7), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .strokeBorder(item.isOn ? FBTheme.accent : FBTheme.accent.opacity(0.08), lineWidth: item.isOn ? 2 : 1)
            }
        }
        .buttonStyle(.plain)
        .contextMenu {
            Button {
                presentShareSheet(with: AppURL.pbFolders.appendingPathComponent(item.folderName))
            } label: {
                Label("Share data folder", systemImage: "square.and.arrow.up")
            }
            Button(role: .destructive) {
                delete(item)
            } label: {
                Label("Delete", systemImage: "trash")
            }
        }
    }

    private func reload() {
        items = PosterBoardService.shared.storedObjects
    }

    private func toggle(_ item: TendiesObject) {
        guard let index = items.firstIndex(where: { $0.id == item.id }) else { return }
        let willBeOn = !items[index].isOn
        if willBeOn {
            let descriptorCount = items.filter(\.isOn).flatMap(\.descrNames).count + item.descrNames.count
            if descriptorCount > 15 {
                Alertinator.shared.alert(
                    title: "too many wallpapers",
                    body: "PosterBoard gets grumpy above 15 descriptors. deselect another pack first."
                )
                return
            }
        }
        items[index].isOn = willBeOn
        PosterBoardService.shared.setSelection(id: item.id, isOn: willBeOn)
        Haptic.shared.play(.light)
    }

    private func apply() {
        guard !selected.isEmpty else { return }
        if selected.flatMap(\.descrNames).count > 15 {
            Alertinator.shared.alert(
                title: "too many wallpapers",
                body: "PosterBoard gets grumpy above 15 descriptors. deselect another pack first.",
                actionLabel: "apply anyway"
            ) {
                reallyApply()
            }
        } else {
            reallyApply()
        }
    }

    private func reallyApply() {
        let chosen = selected
        guard !chosen.isEmpty else { return }
        isWorking = true
        FBHUD.shared.begin("applying wallpapers", lines: [
            "checking PosterBoard container",
            "copying \(chosen.flatMap(\.descrNames).count) descriptor(s)",
            "writing wallpaper metadata"
        ])

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
            let result = PosterBoardService.shared.applyObjects(chosen)
            isWorking = false
            if result.0 {
                Haptic.shared.play(.soft)
                FBHUD.shared.complete(lines: [
                    "[ok] descriptors copied",
                    "[ok] restart PosterBoard to load them"
                ], acceptLabel: "open posterboard") {
                    Alertinator.shared.alert(
                        title: "restart PosterBoard",
                        body: "wallpapers are copied. PosterBoard will open now — kill it from the app switcher, then open it again. if nothing shows up, use reset and retry.",
                        showCancel: false,
                        actionLabel: "open PosterBoard"
                    ) {
                        openApp(withBID: SysBID.poster)
                    }
                }
            } else {
                let message = result.1.isEmpty
                    ? "the descriptors could not be copied. reset wallpapers and try again."
                    : result.1
                FBHUD.shared.fail(message) {
                    Alertinator.shared.alert(title: "apply failed", body: message)
                }
            }
        }
    }

    private func delete(_ item: TendiesObject) {
        PosterBoardService.shared.removeObject(id: item.id)
        withAnimation {
            items.removeAll { $0.id == item.id }
        }
    }

    private func handleImport(_ result: Result<[URL], Error>) {
        switch result {
        case .success(let urls):
            guard let url = urls.first else { return }
            if let object = PosterBoardService.shared.importTendies(at: url) {
                withAnimation {
                    items = PosterBoardService.shared.storedObjects
                }
                Haptic.shared.play(.soft)
                Alertinator.shared.alert(title: "imported \(object.name)", body: "select it and hit apply when you're ready.")
            } else {
                Alertinator.shared.alert(
                    title: "import failed",
                    body: PBMsg.imprtFailed
                )
            }
        case .failure(let error):
            Alertinator.shared.alert(title: "import failed", body: error.localizedDescription)
        }
    }

    private func fetchHash() {
        guard !mgr.isFetching else { return }
        mgr.isFetching = true
        DispatchQueue.global(qos: .userInitiated).async {
            let ok = mgr.getHashesRamp()
            DispatchQueue.main.async {
                mgr.isFetching = false
                if !ok {
                    Alertinator.shared.alert(
                        title: "container fetch failed",
                        body: "raise the max inode in Settings and try again."
                    )
                }
            }
        }
    }
}
