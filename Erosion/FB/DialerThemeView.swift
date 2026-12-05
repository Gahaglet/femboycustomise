//
//  DialerThemeView.swift
//  femboycustomise
//
//  .passthm keypad skins for the Phone app.
//

import SwiftUI
import UniformTypeIdentifiers

struct DialerThemeView: View {
    @EnvironmentObject private var mgr: ErosionManager
    @AppStorage("mpContainerHash") private var mpContainerHash = ""
    @ObservedObject private var store = PassthmStore.shared

    @State private var showImporter = false
    @State private var showResetConfirm = false
    @State private var selected: PassthmTheme?
    @State private var isWorking = false

    private let keyOrder = ["1", "2", "3", "4", "5", "6", "7", "8", "9", "*", "0", "#"]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    header

                    if store.themes.isEmpty {
                        emptyState
                    } else {
                        VStack(spacing: 12) {
                            ForEach(store.themes) { theme in
                                themeCard(theme)
                            }
                        }
                    }

                    if mpContainerHash.isEmpty {
                        hashWarning
                    }

                    Text("after applying: open the Phone app and switch the keypad appearance until your keys show up. do not force-kill Phone.")
                        .font(.system(size: 10, weight: .medium, design: .rounded))
                        .foregroundStyle(FBTheme.muted)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 12)
                }
                .padding(16)
            }
            .background(FBTheme.background)
            .navigationTitle("dialer")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        Button {
                            showImporter = true
                        } label: {
                            Label("Import .passthm", systemImage: "square.and.arrow.down")
                        }
                        Button {
                            installStarter()
                        } label: {
                            Label("Install starter dialer", systemImage: "gift")
                        }
                        Divider()
                        Button {
                            openApp(withBID: SysBID.phone)
                        } label: {
                            Label("Open Phone", systemImage: "arrow.up.right.square")
                        }
                        Button(role: .destructive) {
                            showResetConfirm = true
                        } label: {
                            Label("Reset keypad cache", systemImage: "trash")
                        }
                    } label: {
                        Image(systemName: "ellipsis.circle.fill")
                            .foregroundStyle(FBTheme.softPink)
                    }
                }
            }
            .sheet(item: $selected) { theme in
                themePreview(theme)
            }
            .fileImporter(isPresented: $showImporter, allowedContentTypes: [.item], allowsMultipleSelection: false) { result in
                handleImport(result)
            }
            .confirmationDialog("reset the dialer?", isPresented: $showResetConfirm, titleVisibility: .visible) {
                Button("reset keypad cache", role: .destructive) {
                    let ok = store.resetKeypads()
                    Alertinator.shared.alert(
                        title: ok ? "dialer reset" : "reset failed",
                        body: ok ? KPMsg.applyComp : (store.lastError ?? "try fetching the phone container again.")
                    )
                }
                Button("cancel", role: .cancel) {}
            } message: {
                Text("this deletes the cached TelephonyUI-10 images. the system will recreate the stock keys.")
            }
            .onAppear {
                store.reload()
            }
        }
    }

    private var header: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text("dialer themes")
                    .font(.system(size: 26, weight: .black, design: .rounded))
                    .foregroundStyle(FBTheme.cream)
                Text("\(store.themes.count) theme\(store.themes.count == 1 ? "" : "s") · .passthm")
                    .font(.system(size: 11, weight: .semibold, design: .monospaced))
                    .foregroundStyle(FBTheme.softPink)
            }
            Spacer()
            Image(systemName: "circle.grid.3x3.fill")
                .font(.title2)
                .foregroundStyle(FBTheme.gradient)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var emptyState: some View {
        VStack(spacing: 14) {
            Image(systemName: "circle.grid.3x3.fill")
                .font(.system(size: 54, weight: .black))
                .foregroundStyle(FBTheme.gradient)
                .padding(.top, 12)
            Text("no dialer themes")
                .font(.system(size: 20, weight: .black, design: .rounded))
                .foregroundStyle(FBTheme.cream)
            Text("import a .passthm theme, or start with the bundled pink keypad. it replaces the key artwork in the Phone app.")
                .font(.system(size: 13, weight: .medium, design: .rounded))
                .foregroundStyle(FBTheme.muted)
                .multilineTextAlignment(.center)

            Button {
                showImporter = true
            } label: {
                ButtonLabel("Import .passthm", symbol: "square.and.arrow.down")
                    .font(.system(size: 14, weight: .heavy, design: .rounded))
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.plain)
            .padding(.vertical, 13)
            .background(FBTheme.gradient, in: Capsule())
            .foregroundStyle(.white)
            .padding(.horizontal, 20)
        }
        .fbCard(padding: 20, radius: 28)
    }

    private var hashWarning: some View {
        HStack(spacing: 11) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(.orange)
            VStack(alignment: .leading, spacing: 2) {
                Text("Phone is not connected")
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
            .foregroundStyle(FBTheme.pink)
            .disabled(mgr.isFetching)
        }
        .fbCard(padding: 13, radius: 20)
    }

    private func themeCard(_ theme: PassthmTheme) -> some View {
        HStack(spacing: 13) {
            Button {
                selected = theme
            } label: {
                Group {
                    if let image = theme.preview {
                        Image(uiImage: image)
                            .resizable()
                            .scaledToFit()
                            .padding(7)
                    } else {
                        Image(systemName: "circle.grid.3x3")
                            .font(.title)
                            .foregroundStyle(FBTheme.pink)
                    }
                }
                .frame(width: 76, height: 76)
                .background(FBTheme.bgLift, in: RoundedRectangle(cornerRadius: 19, style: .continuous))
            }
            .buttonStyle(.plain)

            VStack(alignment: .leading, spacing: 3) {
                Text(theme.name)
                    .font(.system(size: 14, weight: .black, design: .rounded))
                    .foregroundStyle(FBTheme.cream)
                    .lineLimit(1)
                Text("\(theme.keyCount) keys · imported \(theme.importedAt.formatted(date: .abbreviated, time: .omitted))")
                    .font(.system(size: 10, weight: .medium, design: .monospaced))
                    .foregroundStyle(FBTheme.muted)
                Text("tap the preview to inspect all keys")
                    .font(.system(size: 9, weight: .medium, design: .rounded))
                    .foregroundStyle(FBTheme.softPink.opacity(0.8))
            }

            Spacer(minLength: 4)

            VStack(spacing: 7) {
                Button {
                    apply(theme)
                } label: {
                    Image(systemName: "heart.fill")
                        .font(.system(size: 14, weight: .black))
                        .frame(width: 38, height: 38)
                        .background(FBTheme.pink, in: Circle())
                        .foregroundStyle(FBTheme.bg)
                }
                .buttonStyle(.plain)
                .disabled(isWorking)

                Menu {
                    Button(role: .destructive) {
                        store.delete(theme)
                    } label: {
                        Label("Delete", systemImage: "trash")
                    }
                    Button {
                        presentShareSheet(with: theme.url)
                    } label: {
                        Label("Share .passthm", systemImage: "square.and.arrow.up")
                    }
                } label: {
                    Image(systemName: "ellipsis")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(FBTheme.muted)
                }
            }
        }
        .fbCard(padding: 12, radius: 24)
    }

    private func themePreview(_ theme: PassthmTheme) -> some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    if let image = theme.preview {
                        Image(uiImage: image)
                            .resizable()
                            .scaledToFit()
                            .frame(maxWidth: 170)
                            .shadow(color: FBTheme.pink.opacity(0.35), radius: 24)
                    }

                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 3), spacing: 10) {
                        ForEach(keyOrder, id: \.self) { key in
                            VStack(spacing: 5) {
                                if let image = theme.image(for: key) {
                                    Image(uiImage: image)
                                        .resizable()
                                        .scaledToFit()
                                        .frame(width: 66, height: 66)
                                } else {
                                    RoundedRectangle(cornerRadius: 16)
                                        .fill(FBTheme.card)
                                        .frame(width: 66, height: 66)
                                        .overlay {
                                            Text("—")
                                                .foregroundStyle(FBTheme.muted)
                                        }
                                }
                                Text(key == "*" ? "star" : key == "#" ? "pound" : key)
                                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                                    .foregroundStyle(FBTheme.muted)
                            }
                        }
                    }
                    .fbCard()

                    Button {
                        apply(theme)
                        selected = nil
                    } label: {
                        ButtonLabel("apply this dialer", symbol: "heart.fill")
                            .font(.system(size: 15, weight: .black, design: .rounded))
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.plain)
                    .padding(.vertical, 14)
                    .background(FBTheme.gradient, in: Capsule())
                    .foregroundStyle(.white)

                    Text("\(theme.name) · \(theme.keyCount) keys")
                        .font(.system(size: 10, weight: .medium, design: .monospaced))
                        .foregroundStyle(FBTheme.muted)
                }
                .padding(18)
            }
            .background(FBTheme.background)
            .navigationTitle("preview")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("close") { selected = nil }
                        .foregroundStyle(FBTheme.pink)
                }
            }
        }
    }

    // MARK: - actions

    private func apply(_ theme: PassthmTheme) {
        isWorking = true
        let ok = store.apply(theme)
        isWorking = false
        if ok {
            Alertinator.shared.alert(title: "dialer applied", body: KPMsg.applyComp)
        } else {
            Alertinator.shared.alert(
                title: "could not apply dialer",
                body: store.lastError ?? "check that the phone container hash is fresh."
            )
        }
    }

    private func handleImport(_ result: Result<[URL], Error>) {
        switch result {
        case .success(let urls):
            guard let url = urls.first else { return }
            if let theme = store.importTheme(at: url) {
                Alertinator.shared.alert(
                    title: "imported \(theme.name)",
                    body: "\(theme.keyCount) keys ready. tap the heart to apply."
                )
            } else {
                Alertinator.shared.alert(
                    title: "import failed",
                    body: store.lastError ?? "make sure this is a valid .passthm archive."
                )
            }
        case .failure(let error):
            Alertinator.shared.alert(title: "import failed", body: error.localizedDescription)
        }
    }

    private func installStarter() {
        guard let pack = FBPacks.dialers.first, let url = FBPacks.url(for: pack) else {
            Alertinator.shared.alert(title: "pack missing", body: "the starter dialer was not bundled.")
            return
        }
        if let theme = store.importTheme(at: url) {
            Haptic.shared.play(.soft)
            Alertinator.shared.alert(
                title: "starter dialer installed",
                body: "\(theme.name) is ready. tap the heart to apply it."
            )
        } else {
            Alertinator.shared.alert(
                title: "could not install starter",
                body: store.lastError ?? "the bundled .passthm could not be unpacked."
            )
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
