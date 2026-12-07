//
//  ContentView.swift
//  femboycustomise
//
//  Home. Near-black, loud, and actually useful.
//

import SwiftUI

struct ContentView: View {
    @Binding var selectedTab: Int

    @EnvironmentObject private var mgr: ErosionManager
    @AppStorage("ogMachineName") private var ogMachineName = ""
    @AppStorage("pbContainerHash") private var pbContainerHash = ""
    @AppStorage("mpContainerHash") private var mpContainerHash = ""

    @State private var showSettings = false
    @State private var wallpapers: [TendiesObject] = []
    @State private var refreshTick = 0

    private var status: FBDeviceStatus { FBDeviceStatus.current }
    private var readyToApply: Bool { !pbContainerHash.isEmpty && !mpContainerHash.isEmpty }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 18) {
                    hero

                    quickActions

                    latestWallpapers

                    setupCard

                    Text("built on Erosion · GPLv3 · CAPlayground template CC BY-NC-SA 4.0")
                        .font(.system(size: 10, weight: .medium, design: .monospaced))
                        .foregroundStyle(FBTheme.muted.opacity(0.75))
                        .multilineTextAlignment(.center)
                        .padding(.bottom, 20)
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
            }
            .background(FBTheme.background)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showSettings = true
                    } label: {
                        Image(systemName: "gearshape.fill")
                            .foregroundStyle(FBTheme.accentSoft)
                    }
                }
            }
            .sheet(isPresented: $showSettings) {
                SettingsView()
            }
            .onAppear(perform: prepare)
            .onChange(of: refreshTick) { _, _ in
                wallpapers = PosterBoardService.shared.storedObjects
            }
        }
    }

    // MARK: - hero

    private var hero: some View {
        VStack(spacing: 12) {
            FBHero(
                title: "femboycustomise",
                subtitle: "wallpapers, dialers, and ca projects. all on-device.",
                height: 235
            )

            HStack(spacing: 8) {
                FBStatusPill(
                    text: status.displayName,
                    symbol: "iphone.gen3",
                    tint: FBTheme.accentSoft
                )
                FBStatusPill(
                    text: "iOS \(status.systemVersion)",
                    symbol: "heart.text.square.fill",
                    tint: status.isSupportedOS ? FBTheme.accent : .orange
                )
                FBStatusPill(
                    text: status.isSupportedOS ? "worse_query ready" : "unsupported",
                    symbol: status.isSupportedOS ? "checkmark.seal.fill" : "exclamationmark.triangle.fill",
                    tint: status.isSupportedOS ? .green : .orange
                )
            }
        }
    }

    // MARK: - actions

    private var quickActions: some View {
        VStack(alignment: .leading, spacing: 10) {
            FBLabel(title: "what are we doing", symbol: "wand.and.stars")

            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                FBQuickAction(
                    title: "tendies",
                    subtitle: "lock screen packs",
                    symbol: "photo.stack.fill",
                    tint: FBTheme.accent
                ) {
                    selectedTab = 1
                }

                FBQuickAction(
                    title: "dialer",
                    subtitle: "passthm key skins",
                    symbol: "circle.grid.3x3.fill",
                    tint: FBTheme.steel
                ) {
                    selectedTab = 2
                }

                FBQuickAction(
                    title: "ca studio",
                    subtitle: "photo + particles",
                    symbol: "square.3.layers.3d",
                    tint: FBTheme.accentSoft
                ) {
                    selectedTab = 3
                }

                FBQuickAction(
                    title: "more",
                    subtitle: "device + files",
                    symbol: "ellipsis.circle.fill",
                    tint: FBTheme.muted
                ) {
                    selectedTab = 4
                }
            }
        }
    }

    // MARK: - latest wallpapers

    private var latestWallpapers: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                FBLabel(title: "your wallpapers", symbol: "sparkles.rectangle.stack.fill")
                Spacer()
                Button {
                    selectedTab = 1
                } label: {
                    Text("see all")
                        .font(.system(size: 11, weight: .bold, design: .rounded))
                        .foregroundStyle(FBTheme.accent)
                }
            }

            if wallpapers.isEmpty {
                HStack(spacing: 12) {
                    ASCIIArtView()
                        .frame(width: 74, height: 74)
                        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                    VStack(alignment: .leading, spacing: 4) {
                        Text("nothing imported yet")
                            .font(.system(size: 15, weight: .black, design: .rounded))
                            .foregroundStyle(FBTheme.cream)
                        Text("import a .tendies file, or build one in the studio.")
                            .font(.system(size: 12, weight: .medium, design: .rounded))
                            .foregroundStyle(FBTheme.muted)
                    }
                    Spacer()
                }
                .fbCard(padding: 13, radius: 22)
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 12) {
                        ForEach(wallpapers.prefix(6)) { wallpaper in
                            Button {
                                selectedTab = 1
                            } label: {
                                VStack(alignment: .leading, spacing: 7) {
                                    if let image = TendiesPreviewCache.shared.image(for: wallpaper) {
                                        Image(uiImage: image)
                                            .resizable()
                                            .scaledToFill()
                                            .frame(width: 116, height: 190)
                                            .clipped()
                                    } else {
                                        RoundedRectangle(cornerRadius: 18)
                                            .fill(FBTheme.gradient)
                                            .frame(width: 116, height: 190)
                                            .overlay {
                                                Image(systemName: "photo")
                                                    .font(.title2)
                                                    .foregroundStyle(FBTheme.bg.opacity(0.7))
                                            }
                                    }

                                    Text(wallpaper.name)
                                        .font(.system(size: 12, weight: .bold, design: .rounded))
                                        .foregroundStyle(FBTheme.cream)
                                        .lineLimit(1)
                                        .frame(width: 116, alignment: .leading)
                                }
                                .padding(6)
                                .background(FBTheme.card.opacity(0.7), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
        }
    }

    // MARK: - setup

    private var setupCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                FBLabel(title: "setup", symbol: "wrench.and.screwdriver.fill")
                Spacer()
                if mgr.isFetching {
                    ProgressView()
                        .tint(FBTheme.accent)
                }
            }

            setupRow("app group", ok: group != WorseQuery.fallbackGroup, detail: group == WorseQuery.fallbackGroup ? "missing" : "detected")
            setupRow("posterboard container", ok: !pbContainerHash.isEmpty, detail: pbContainerHash.isEmpty ? "not fetched" : "ready")
            setupRow("phone container", ok: !mpContainerHash.isEmpty, detail: mpContainerHash.isEmpty ? "not fetched" : "ready")

            Button {
                fetchHashes()
            } label: {
                ButtonLabel(
                    mgr.isFetching ? "fetching containers..." : (readyToApply ? "refresh containers" : "fetch containers"),
                    symbol: mgr.isFetching ? "showMeProgressPlease" : "arrow.triangle.2.circlepath"
                )
                .font(.system(size: 14, weight: .bold, design: .rounded))
                .frame(maxWidth: .infinity)
            }
            .buttonStyle(.plain)
            .padding(.vertical, 11)
            .background(FBTheme.accent.opacity(0.95), in: Capsule())
            .foregroundStyle(FBTheme.bg)
            .disabled(mgr.isFetching)

            Text("first launch needs one container fetch. if it fails, open Settings and raise the max inode.")
                .font(.system(size: 10, weight: .medium, design: .rounded))
                .foregroundStyle(FBTheme.muted)
        }
        .fbCard()
    }

    @ViewBuilder
    private func setupRow(_ title: String, ok: Bool, detail: String) -> some View {
        HStack(spacing: 9) {
            Image(systemName: ok ? "heart.fill" : "heart.slash")
                .font(.system(size: 11, weight: .black))
                .foregroundStyle(ok ? FBTheme.accent : FBTheme.muted)
                .frame(width: 16)
            Text(title)
                .font(.system(size: 12, weight: .semibold, design: .rounded))
                .foregroundStyle(FBTheme.cream)
            Spacer()
            Text(detail)
                .font(.system(size: 10, weight: .medium, design: .monospaced))
                .foregroundStyle(ok ? FBTheme.accentSoft : FBTheme.muted)
        }
    }

    // MARK: - behavior

    private func prepare() {
        if ogMachineName.isEmpty {
            ogMachineName = machineName()
        }
        wallpapers = PosterBoardService.shared.storedObjects
        if (pbContainerHash.isEmpty || mpContainerHash.isEmpty) && !mgr.isFetching {
            fetchHashes()
        }
    }

    private func fetchHashes() {
        guard !mgr.isFetching else { return }
        mgr.isFetching = true
        DispatchQueue.global(qos: .userInitiated).async {
            let ok = mgr.getHashesRamp()
            DispatchQueue.main.async {
                mgr.isFetching = false
                if !ok {
                    Alertinator.shared.alert(
                        title: "could not fetch containers",
                        body: "try again with a higher max inode in Settings. the exploit needs the PosterBoard and Phone container paths."
                    )
                }
            }
        }
    }

}

// MARK: - little components

struct FBStatusPill: View {
    var text: String
    var symbol: String
    var tint: Color

    var body: some View {
        HStack(spacing: 5) {
            Image(systemName: symbol)
                .font(.system(size: 9, weight: .black))
            Text(text)
                .font(.system(size: 10, weight: .bold, design: .rounded))
                .lineLimit(1)
        }
        .foregroundStyle(tint)
        .padding(.horizontal, 9)
        .padding(.vertical, 7)
        .background(tint.opacity(0.12), in: Capsule())
        .overlay {
            Capsule().strokeBorder(tint.opacity(0.22), lineWidth: 1)
        }
    }
}

struct FBQuickAction: View {
    var title: String
    var subtitle: String
    var symbol: String
    var tint: Color
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 11) {
                ZStack {
                    RoundedRectangle(cornerRadius: 13, style: .continuous)
                        .fill(tint.opacity(0.16))
                        .frame(width: 42, height: 42)
                    Image(systemName: symbol)
                        .font(.system(size: 17, weight: .black))
                        .foregroundStyle(tint)
                }
                VStack(alignment: .leading, spacing: 1) {
                    Text(title)
                        .font(.system(size: 14, weight: .black, design: .rounded))
                        .foregroundStyle(FBTheme.cream)
                    Text(subtitle)
                        .font(.system(size: 10, weight: .medium, design: .rounded))
                        .foregroundStyle(FBTheme.muted)
                        .lineLimit(1)
                }
                Spacer(minLength: 0)
            }
            .padding(12)
            .background(FBTheme.card.opacity(0.78), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .strokeBorder(tint.opacity(0.16), lineWidth: 1)
            }
        }
        .buttonStyle(.plain)
    }
}
