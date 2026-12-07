//
//  MoreView.swift
//  femboycustomise
//
//  Device info, the classic engines, files, logs, and the boring legal stuff.
//

import SwiftUI

struct MoreView: View {
    @EnvironmentObject private var mgr: ErosionManager
    @AppStorage("pbContainerHash") private var pbContainerHash = ""
    @AppStorage("mpContainerHash") private var mpContainerHash = ""

    @State private var showFiles = false
    @State private var showSettings = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    header

                    VStack(alignment: .leading, spacing: 10) {
                        FBLabel(title: "this device", symbol: "iphone.gen3")
                        NavigationLink(destination: DeviceCheckView()) {
                            moreRow(
                                title: "device + compatibility",
                                subtitle: "\(FBDeviceStatus.current.displayName) · iOS \(FBDeviceStatus.current.systemVersion)",
                                symbol: "checkmark.seal.fill",
                                tint: FBTheme.accent
                            )
                        }
                        .buttonStyle(.plain)
                    }

                    VStack(alignment: .leading, spacing: 10) {
                        FBLabel(title: "classic engines", symbol: "wrench.and.screwdriver.fill")
                        NavigationLink(destination: PosterBoardView()) {
                            moreRow(
                                title: "wallpaper engine",
                                subtitle: "legacy .tendies library and reset tools",
                                symbol: "photo.stack.fill",
                                tint: FBTheme.accentSoft
                            )
                        }
                        .buttonStyle(.plain)

                        NavigationLink(destination: KeypadView()) {
                            moreRow(
                                title: "dialer engine",
                                subtitle: "manual keypad editing and sizing",
                                symbol: "circle.grid.3x3.fill",
                                tint: FBTheme.steel
                            )
                        }
                        .buttonStyle(.plain)

                        NavigationLink(destination: ConfigView()) {
                            moreRow(
                                title: "configuration tweaks",
                                subtitle: "MDM / supervision settings. risky.",
                                symbol: "gearshape.2.fill",
                                tint: .orange
                            )
                        }
                        .buttonStyle(.plain)

                        NavigationLink(destination: OperationsView()) {
                            moreRow(
                                title: "file operations",
                                subtitle: "copy, move, and write system files",
                                symbol: "arrow.left.arrow.right",
                                tint: FBTheme.muted
                            )
                        }
                        .buttonStyle(.plain)
                    }

                    VStack(alignment: .leading, spacing: 10) {
                        FBLabel(title: "toolbox", symbol: "shippingbox.fill")

                        Button {
                            showFiles = true
                        } label: {
                            moreRow(
                                title: "file browser",
                                subtitle: "containers, app groups, system paths",
                                symbol: "folder.fill",
                                tint: FBTheme.accentSoft
                            )
                        }
                        .buttonStyle(.plain)

                        NavigationLink(destination: logsView) {
                            moreRow(
                                title: "logs",
                                subtitle: "what the exploit is doing",
                                symbol: "apple.terminal.fill",
                                tint: FBTheme.muted
                            )
                        }
                        .buttonStyle(.plain)

                        Button {
                            showSettings = true
                        } label: {
                            moreRow(
                                title: "settings",
                                subtitle: "container hashes, inode intensity, credits",
                                symbol: "gearshape.fill",
                                tint: FBTheme.accent
                            )
                        }
                        .buttonStyle(.plain)
                    }

                    VStack(alignment: .leading, spacing: 10) {
                        FBLabel(title: "danger zone", symbol: "exclamationmark.octagon.fill")
                        Button {
                            mgr.shouldRespring = true
                        } label: {
                            moreRow(
                                title: "respring",
                                subtitle: "apply system-level changes",
                                symbol: "arrow.clockwise",
                                tint: .orange
                            )
                        }
                        .buttonStyle(.plain)

                        Text("everything here writes outside the app sandbox. if a tweak fails, do not spam apply. reset, restart PosterBoard or Phone, and try once more. this app is a fork of Erosion and keeps its GPLv3 license.")
                            .font(.system(size: 10, weight: .medium, design: .rounded))
                            .foregroundStyle(FBTheme.muted)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .fbCard()

                    VStack(spacing: 6) {
                        Text("femboycustomise \(AppInfo.appVersion)")
                            .font(.system(size: 11, weight: .black, design: .rounded))
                            .foregroundStyle(FBTheme.cream)
                        Text("built on Erosion · worse_query by forcequitOS")
                            .font(.system(size: 9, weight: .medium, design: .monospaced))
                            .foregroundStyle(FBTheme.muted)
                        Link("source code", destination: URL(string: "https://github.com/Gahaglet/femboycustomise")!)
                            .font(.system(size: 10, weight: .bold, design: .rounded))
                            .foregroundStyle(FBTheme.accent)
                    }
                    .padding(.bottom, 24)
                }
                .padding(16)
            }
            .background(FBTheme.background)
            .navigationTitle("more")
            .navigationBarTitleDisplayMode(.inline)
            .fullScreenCover(isPresented: $showFiles) {
                FMRootView()
                    .environmentObject(mgr)
            }
            .sheet(isPresented: $showSettings) {
                SettingsView()
            }
        }
    }

    private var header: some View {
        HStack(spacing: 12) {
            ASCIIArtView()
                .frame(width: 66, height: 66)
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            VStack(alignment: .leading, spacing: 3) {
                Text("more")
                    .font(.system(size: 26, weight: .black, design: .rounded))
                    .foregroundStyle(FBTheme.cream)
                Text(pbContainerHash.isEmpty || mpContainerHash.isEmpty ? "containers not ready" : "containers connected")
                    .font(.system(size: 11, weight: .semibold, design: .monospaced))
                    .foregroundStyle(pbContainerHash.isEmpty || mpContainerHash.isEmpty ? .orange : FBTheme.accentSoft)
            }
            Spacer()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var logsView: some View {
        ScrollView {
            Text(mgr.logOutput)
                .font(.system(size: 10, weight: .regular, design: .monospaced))
                .foregroundStyle(FBTheme.cream)
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(14)
        }
        .background(FBTheme.bg)
        .navigationTitle("logs")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    UIPasteboard.general.string = mgr.logOutput
                    Haptic.shared.play(.soft)
                } label: {
                    Image(systemName: "doc.on.doc")
                        .foregroundStyle(FBTheme.accent)
                }
            }
        }
    }

    private func moreRow(title: String, subtitle: String, symbol: String, tint: Color) -> some View {
        HStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 13, style: .continuous)
                    .fill(tint.opacity(0.14))
                    .frame(width: 40, height: 40)
                Image(systemName: symbol)
                    .font(.system(size: 16, weight: .black))
                    .foregroundStyle(tint)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 13, weight: .bold, design: .rounded))
                    .foregroundStyle(FBTheme.cream)
                Text(subtitle)
                    .font(.system(size: 10, weight: .medium, design: .rounded))
                    .foregroundStyle(FBTheme.muted)
                    .lineLimit(2)
            }
            Spacer(minLength: 4)
            Image(systemName: "chevron.right")
                .font(.system(size: 10, weight: .bold))
                .foregroundStyle(FBTheme.muted.opacity(0.6))
        }
        .padding(12)
        .background(FBTheme.card.opacity(0.72), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }
}
