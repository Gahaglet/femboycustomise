//
//  StudioView.swift
//  femboycustomise
//
//  CAPlayground .ca import, on-device .tendies export, and the static editor.
//

import PhotosUI
import SwiftUI
import UniformTypeIdentifiers
import UIKit

struct StudioView: View {
    @ObservedObject private var store = CAProjectStore.shared

    @State private var showImporter = false
    @State private var isImporting = false

    private let columns = [
        GridItem(.flexible(), spacing: 12),
        GridItem(.flexible(), spacing: 12)
    ]

    private let actionColumns = [
        GridItem(.flexible(), spacing: 10),
        GridItem(.flexible(), spacing: 10)
    ]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    header

                    LazyVGrid(columns: actionColumns, spacing: 10) {
                        Button {
                            showImporter = true
                        } label: {
                            studioAction(
                                title: "import .ca",
                                subtitle: "ca project",
                                symbol: "square.and.arrow.down.fill"
                            )
                        }
                        .buttonStyle(.plain)

                        NavigationLink(destination: LayeredProjectsView()) {
                            studioAction(
                                title: "layers",
                                subtitle: "lock, home, aod",
                                symbol: "square.3.layers.3d"
                            )
                        }
                        .buttonStyle(.plain)

                        NavigationLink(destination: StaticEditorView()) {
                            studioAction(
                                title: "photo",
                                subtitle: "photo + particles",
                                symbol: "paintbrush.pointed.fill"
                            )
                        }
                        .buttonStyle(.plain)

                        NavigationLink(destination: ParticleStudioView()) {
                            studioAction(
                                title: "particles",
                                subtitle: "animated layers",
                                symbol: "sparkles"
                            )
                        }
                        .buttonStyle(.plain)
                    }

                    if isImporting {
                        HStack(spacing: 10) {
                            ProgressView().tint(FBTheme.accent)
                            Text("unpacking project...")
                                .font(.system(size: 12, weight: .semibold, design: .rounded))
                                .foregroundStyle(FBTheme.accentSoft)
                        }
                        .fbCard(padding: 13, radius: 18)
                    }

                    if store.projects.isEmpty {
                        emptyState
                    } else {
                        VStack(alignment: .leading, spacing: 10) {
                            FBLabel(title: "your projects", symbol: "square.3.layers.3d")
                            LazyVGrid(columns: columns, spacing: 12) {
                                ForEach(store.projects) { project in
                                    NavigationLink(value: project) {
                                        projectCard(project)
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                    }

                    Text("imported .ca projects keep their original CoreAnimation layers when applied. photo flattens a design and can add live particles on top; particles builds a sprite-only moving wallpaper. layers builds a wallpaper from photos, gifs and shapes, with its own lock, home and always-on look.")
                        .font(.system(size: 10, weight: .medium, design: .rounded))
                        .foregroundStyle(FBTheme.muted)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 10)
                }
                .padding(16)
            }
            .background(FBTheme.background)
            .navigationTitle("ca studio")
            .navigationBarTitleDisplayMode(.inline)
            .navigationDestination(for: CAProject.self) { project in
                CAProjectDetailView(project: project)
            }
            .fileImporter(isPresented: $showImporter, allowedContentTypes: [.item], allowsMultipleSelection: false) { result in
                importProject(result)
            }
        }
    }

    private var header: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text("ca studio")
                    .font(.system(size: 26, weight: .black, design: .rounded))
                    .foregroundStyle(FBTheme.cream)
                Text("\(store.projects.count) project\(store.projects.count == 1 ? "" : "s") · on-device")
                    .font(.system(size: 11, weight: .semibold, design: .monospaced))
                    .foregroundStyle(FBTheme.accentSoft)
            }
            Spacer()
            Image(systemName: "square.3.layers.3d")
                .font(.title2)
                .foregroundStyle(FBTheme.gradient)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var emptyState: some View {
        VStack(spacing: 14) {
            ASCIIArtView()
                .frame(maxWidth: 220)
            Text("no projects yet")
                .font(.system(size: 20, weight: .black, design: .rounded))
                .foregroundStyle(FBTheme.cream)
            Text("export a project from CAPlayground, then import the .ca file here. we wrap it in a PosterBoard template and keep the animation.")
                .font(.system(size: 13, weight: .medium, design: .rounded))
                .foregroundStyle(FBTheme.muted)
                .multilineTextAlignment(.center)

            Button {
                showImporter = true
            } label: {
                ButtonLabel("Import .ca", symbol: "square.and.arrow.down")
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

    private func studioAction(title: String, subtitle: String, symbol: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Image(systemName: symbol)
                .font(.system(size: 20, weight: .black))
                .foregroundStyle(FBTheme.accent)
            Text(title)
                .font(.system(size: 15, weight: .black, design: .rounded))
                .foregroundStyle(FBTheme.cream)
            Text(subtitle)
                .font(.system(size: 10, weight: .medium, design: .rounded))
                .foregroundStyle(FBTheme.muted)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(FBTheme.card.opacity(0.78), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .strokeBorder(FBTheme.accent.opacity(0.18), lineWidth: 1)
        }
    }

    private func projectCard(_ project: CAProject) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            Group {
                if let preview = store.preview(for: project) {
                    Image(uiImage: preview)
                        .resizable()
                        .scaledToFill()
                } else {
                    RoundedRectangle(cornerRadius: 18)
                        .fill(FBTheme.gradient)
                        .overlay {
                            Image(systemName: "square.3.layers.3d")
                                .font(.title)
                                .foregroundStyle(FBTheme.bg.opacity(0.7))
                        }
                }
            }
            .frame(height: 205)
            .frame(maxWidth: .infinity)
            .clipped()
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(alignment: .topLeading) {
                Text(project.isGyro ? "gyro" : "layered")
                    .font(.system(size: 9, weight: .black, design: .rounded))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 5)
                    .background(FBTheme.bg.opacity(0.8), in: Capsule())
                    .foregroundStyle(FBTheme.accentSoft)
                    .padding(8)
            }

            Text(project.name)
                .font(.system(size: 13, weight: .black, design: .rounded))
                .foregroundStyle(FBTheme.cream)
                .lineLimit(1)
            Text(project.layerSummary)
                .font(.system(size: 9, weight: .medium, design: .monospaced))
                .foregroundStyle(FBTheme.muted)
                .lineLimit(1)
        }
        .padding(7)
        .background(FBTheme.card.opacity(0.7), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
    }

    private func importProject(_ result: Result<[URL], Error>) {
        switch result {
        case .success(let urls):
            guard let url = urls.first else { return }
            isImporting = true
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
                let project = store.importProject(at: url)
                isImporting = false
                if let project {
                    Haptic.shared.play(.soft)
                    Alertinator.shared.alert(
                        title: "imported \(project.name)",
                        body: "\(project.layerSummary) detected. open it to add the wallpaper."
                    )
                } else {
                    Alertinator.shared.alert(
                        title: "import failed",
                        body: store.lastError ?? "that .ca project could not be read."
                    )
                }
            }
        case .failure(let error):
            Alertinator.shared.alert(title: "import failed", body: error.localizedDescription)
        }
    }
}

// MARK: - project detail

struct CAProjectDetailView: View {
    let project: CAProject

    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var store = CAProjectStore.shared
    @AppStorage("pbContainerHash") private var pbContainerHash = ""

    @State private var isWorking = false
    @State private var generated: URL?
    @State private var showDeleteConfirm = false

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                preview
                details
                actions
            }
            .padding(16)
        }
        .background(FBTheme.background)
        .navigationTitle(project.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button {
                        share()
                    } label: {
                        Label("Share .tendies", systemImage: "square.and.arrow.up")
                    }
                    Button(role: .destructive) {
                        showDeleteConfirm = true
                    } label: {
                        Label("Delete project", systemImage: "trash")
                    }
                } label: {
                    Image(systemName: "ellipsis.circle.fill")
                        .foregroundStyle(FBTheme.accentSoft)
                }
            }
        }
        .confirmationDialog("delete this project?", isPresented: $showDeleteConfirm, titleVisibility: .visible) {
            Button("delete", role: .destructive) {
                store.delete(project)
                dismiss()
            }
            Button("cancel", role: .cancel) {}
        } message: {
            Text("the imported CA files will be removed from the app.")
        }
    }

    private var preview: some View {
        Group {
            if let image = store.preview(for: project) {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
            } else {
                ZStack {
                    FBTheme.gradient
                    ASCIIArtView()
                        .padding(24)
                }
            }
        }
        .frame(height: 360)
        .frame(maxWidth: .infinity)
        .clipped()
        .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
        .overlay(alignment: .bottomLeading) {
            LinearGradient(colors: [.clear, FBTheme.bg.opacity(0.9)], startPoint: .top, endPoint: .bottom)
                .frame(height: 140)
                .overlay(alignment: .bottomLeading) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(project.name)
                            .font(.system(size: 22, weight: .black, design: .rounded))
                            .foregroundStyle(FBTheme.cream)
                        Text(project.isGyro ? "ParameterizedCA · gyro" : "LayeredAnimation")
                            .font(.system(size: 10, weight: .semibold, design: .monospaced))
                            .foregroundStyle(FBTheme.accentSoft)
                    }
                    .padding(16)
                }
                .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
        }
    }

    private var details: some View {
        VStack(alignment: .leading, spacing: 12) {
            FBLabel(title: "project", symbol: "info.circle.fill")

            HStack(spacing: 7) {
                layerChip("background", on: project.hasBackground)
                layerChip("floating", on: project.hasFloating)
                layerChip("wallpaper", on: project.hasWallpaper)
            }

            Text("imported \(project.importedAt.formatted(date: .abbreviated, time: .shortened))")
                .font(.system(size: 10, weight: .medium, design: .monospaced))
                .foregroundStyle(FBTheme.muted)

            Text(project.isGyro
                 ? "this project uses one Wallpaper.ca and wants device motion. it goes into the gyro template."
                 : "this project uses Background.ca + Floating.ca. the original CA folders are copied into the layered template, so animation and emitters stay intact.")
                .font(.system(size: 12, weight: .medium, design: .rounded))
                .foregroundStyle(FBTheme.accentSoft.opacity(0.9))
                .fixedSize(horizontal: false, vertical: true)
        }
        .fbCard()
    }

    private var actions: some View {
        VStack(spacing: 10) {
            Button {
                addToLibrary(applyNow: false)
            } label: {
                ButtonLabel(isWorking ? "working..." : "add to wallpapers", symbol: isWorking ? "showMeProgressPlease" : "plus.circle.fill")
                    .font(.system(size: 14, weight: .black, design: .rounded))
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.plain)
            .padding(.vertical, 13)
            .background(FBTheme.card, in: Capsule())
            .foregroundStyle(FBTheme.cream)
            .overlay {
                Capsule().strokeBorder(FBTheme.accent.opacity(0.3), lineWidth: 1)
            }
            .disabled(isWorking)

            Button {
                addToLibrary(applyNow: true)
            } label: {
                ButtonLabel(isWorking ? "working..." : "build + apply now", symbol: isWorking ? "showMeProgressPlease" : "heart.fill")
                    .font(.system(size: 15, weight: .black, design: .rounded))
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.plain)
            .padding(.vertical, 14)
            .background(FBTheme.gradient, in: Capsule())
            .foregroundStyle(FBTheme.bg)
            .disabled(isWorking)

            if pbContainerHash.isEmpty {
                Text("PosterBoard is not connected. fetch containers on the home screen first.")
                    .font(.system(size: 10, weight: .medium, design: .rounded))
                    .foregroundStyle(.orange)
                    .multilineTextAlignment(.center)
            }
        }
    }

    private func layerChip(_ title: String, on: Bool) -> some View {
        Text(title)
            .font(.system(size: 9, weight: .heavy, design: .rounded))
            .padding(.horizontal, 8)
            .padding(.vertical, 5)
            .background(on ? FBTheme.accent.opacity(0.18) : FBTheme.bgLift, in: Capsule())
            .foregroundStyle(on ? FBTheme.accent : FBTheme.muted)
    }

    private func addToLibrary(applyNow: Bool) {
        isWorking = true
        FBHUD.shared.begin(applyNow ? "building + applying" : "building wallpaper", lines: [
            "packing \(project.layerSummary)",
            "writing Wallpaper.plist",
            "validating .tendies archive"
        ])

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
            defer { isWorking = false }
            do {
                let url = try store.buildTendies(for: project)
                generated = url
                guard let object = pbHandler.makeObjectFromTendies(at: url) else {
                    let message = "the .tendies was created but PosterBoard could not read it. make sure the project has valid CA files."
                    FBHUD.shared.fail(message) {
                        Alertinator.shared.alert(title: "build failed", body: message)
                    }
                    return
                }
                PosterBoardService.shared.addObject(object)

                if applyNow {
                    guard !pbContainerHash.isEmpty else {
                        FBHUD.shared.complete(lines: [
                            "[ok] saved to wallpapers",
                            "[!] PosterBoard is not connected"
                        ], acceptLabel: "ok") {
                            Alertinator.shared.alert(
                                title: "saved to wallpapers",
                                body: "the wallpaper is in the library, but PosterBoard is not connected. fetch containers on the home screen, then apply it from the wallpapers tab."
                            )
                        }
                        return
                    }
                    PosterBoardService.shared.selectOnly(id: object.id)
                    let result = PosterBoardService.shared.applyObjects([object])
                    if result.0 {
                        Haptic.shared.play(.soft)
                        FBHUD.shared.complete(lines: [
                            "[ok] descriptor copied",
                            "[ok] restart PosterBoard to load it"
                        ], acceptLabel: "open posterboard") {
                            Alertinator.shared.alert(
                                title: "applied \(project.name)",
                                body: "PosterBoard will open. kill it from the app switcher, then open it again to see the new wallpaper.",
                                showCancel: false,
                                actionLabel: "open PosterBoard"
                            ) {
                                openApp(withBID: SysBID.poster)
                            }
                        }
                    } else {
                        let message = result.1.isEmpty ? "reset wallpapers in the wallpapers tab and try again." : result.1
                        FBHUD.shared.fail(message) {
                            Alertinator.shared.alert(title: "saved, but apply failed", body: message)
                        }
                    }
                } else {
                    Haptic.shared.play(.soft)
                    FBHUD.shared.complete(lines: [
                        "[ok] \(object.descrNames.count) descriptor(s) imported",
                        "[ok] available in the wallpapers tab"
                    ], acceptLabel: "nice") {
                        Alertinator.shared.alert(
                            title: "added to wallpapers",
                            body: "\(object.descrNames.count) descriptor(s) imported. apply it from the wallpapers tab when you're ready."
                        )
                    }
                }
            } catch {
                FBHUD.shared.fail(error.localizedDescription) {
                    Alertinator.shared.alert(title: "build failed", body: error.localizedDescription)
                }
            }
        }
    }

    private func share() {
        isWorking = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
            defer { isWorking = false }
            do {
                let url = try store.buildTendies(for: project)
                generated = url
                presentShareSheet(with: url)
            } catch {
                Alertinator.shared.alert(title: "build failed", body: error.localizedDescription)
            }
        }
    }
}

// MARK: - static editor

enum FBWallpaperStyle: String, CaseIterable, Identifiable {
    case ink
    case graphite
    case steel
    case silver

    var id: String { rawValue }

    var title: String {
        switch self {
        case .ink: return "ink"
        case .graphite: return "graphite"
        case .steel: return "steel"
        case .silver: return "silver"
        }
    }

    var colors: [Color] {
        switch self {
        case .ink:
            return [
                Color(red: 0.016, green: 0.018, blue: 0.024),
                Color(red: 0.070, green: 0.075, blue: 0.088),
                Color(red: 0.016, green: 0.018, blue: 0.024)
            ]
        case .graphite:
            return [
                Color(red: 0.055, green: 0.060, blue: 0.070),
                Color(red: 0.19, green: 0.20, blue: 0.23),
                Color(red: 0.045, green: 0.050, blue: 0.060)
            ]
        case .steel:
            return [
                Color(red: 0.18, green: 0.20, blue: 0.24),
                Color(red: 0.44, green: 0.47, blue: 0.53),
                Color(red: 0.10, green: 0.11, blue: 0.14)
            ]
        case .silver:
            return [
                Color(red: 0.84, green: 0.86, blue: 0.90),
                Color(red: 0.96, green: 0.965, blue: 0.975),
                Color(red: 0.66, green: 0.69, blue: 0.74)
            ]
        }
    }

    /// Every style ends under a black bottom scrim, so the caption always
    /// stays light. The preset only changes the artwork behind it.
    var captionColor: Color { .white }
}

struct StaticWallpaperCanvas: View {
    var image: UIImage?
    var caption: String
    var style: FBWallpaperStyle
    var zoom: CGFloat
    var offsetX: CGFloat
    var offsetY: CGFloat
    var width: CGFloat
    var height: CGFloat
    var particleImage: UIImage? = nil
    var particleSettings = ParticleSettings()

    var body: some View {
        ZStack {
            LinearGradient(colors: style.colors, startPoint: .topLeading, endPoint: .bottomTrailing)

            if let image {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
                    .frame(width: width * zoom, height: height * zoom)
                    .offset(x: offsetX * width, y: offsetY * height)
                    .clipped()
            } else {
                ASCIIArtView()
                    .frame(width: width * 0.62)
                    .opacity(0.9)
            }

            LinearGradient(
                colors: [.clear, .clear, Color.black.opacity(0.55)],
                startPoint: .top,
                endPoint: .bottom
            )

            VStack {
                Spacer()
                VStack(spacing: 5) {
                    Text(caption.isEmpty ? "femboycustomise" : caption)
                        .font(.system(size: width * 0.085, weight: .black, design: .rounded))
                        .foregroundStyle(style.captionColor)
                        .multilineTextAlignment(.center)
                        .lineLimit(2)
                        .minimumScaleFactor(0.5)
                    Text("femboycustomise")
                        .font(.system(size: width * 0.028, weight: .bold, design: .monospaced))
                        .tracking(2)
                        .foregroundStyle(style.captionColor.opacity(0.7))
                }
                .padding(.horizontal, width * 0.08)
                .padding(.bottom, height * 0.06)
            }

            if let particleImage {
                ParticleLayerPreview(image: particleImage, settings: particleSettings)
                    .allowsHitTesting(false)
            }
        }
        .frame(width: width, height: height)
        .clipped()
    }
}

struct StaticEditorView: View {
    @State private var pickedItem: PhotosPickerItem?
    @State private var image: UIImage?
    @State private var caption = "femboycustomise"
    @State private var style: FBWallpaperStyle = .ink
    @State private var zoom: CGFloat = 1.0
    @State private var offsetX: CGFloat = 0
    @State private var offsetY: CGFloat = 0
    @State private var isSaving = false
    @State private var isOpeningLayers = false
    @State private var layeredProject: FBLayeredProject?

    @State private var particlesOn = false
    @State private var particleItem: PhotosPickerItem?
    @State private var particleImage: UIImage?
    @State private var particleSettings = ParticleSettings()

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                GeometryReader { geo in
                    StaticWallpaperCanvas(
                        image: image,
                        caption: caption,
                        style: style,
                        zoom: zoom,
                        offsetX: offsetX,
                        offsetY: offsetY,
                        width: geo.size.width,
                        height: geo.size.height,
                        particleImage: particlesOn ? particleImage : nil,
                        particleSettings: particleSettings
                    )
                    .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
                    .overlay {
                        RoundedRectangle(cornerRadius: 26, style: .continuous)
                            .strokeBorder(FBTheme.accent.opacity(0.28), lineWidth: 1)
                    }
                }
                .aspectRatio(393.0 / 852.0, contentMode: .fit)

                PhotosPicker(selection: $pickedItem, matching: .images) {
                    HStack(spacing: 8) {
                        Image(systemName: "photo.on.rectangle.angled")
                        Text(image == nil ? "pick a photo" : "change photo")
                    }
                    .font(.system(size: 14, weight: .heavy, design: .rounded))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 13)
                    .background(FBTheme.card, in: Capsule())
                    .foregroundStyle(FBTheme.cream)
                    .overlay {
                        Capsule().strokeBorder(FBTheme.accent.opacity(0.3), lineWidth: 1)
                    }
                }

                layersCard

                VStack(alignment: .leading, spacing: 12) {
                    FBLabel(title: "edit", symbol: "slider.horizontal.3")

                    TextField("caption", text: $caption)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .padding(12)
                        .background(FBTheme.bgLift, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                        .foregroundStyle(FBTheme.cream)

                    sliderRow("zoom", value: $zoom, range: 1.0...2.6)
                    sliderRow("left / right", value: $offsetX, range: -0.35...0.35)
                    sliderRow("up / down", value: $offsetY, range: -0.35...0.35)

                    Text("background")
                        .font(.system(size: 10, weight: .heavy, design: .rounded))
                        .foregroundStyle(FBTheme.muted)
                        .textCase(.uppercase)

                    HStack(spacing: 9) {
                        ForEach(FBWallpaperStyle.allCases) { option in
                            Button {
                                style = option
                            } label: {
                                VStack(spacing: 5) {
                                    Circle()
                                        .fill(LinearGradient(colors: option.colors, startPoint: .topLeading, endPoint: .bottomTrailing))
                                        .frame(width: 34, height: 34)
                                        .overlay {
                                            Circle().strokeBorder(style == option ? FBTheme.accent : .clear, lineWidth: 2)
                                        }
                                    Text(option.title)
                                        .font(.system(size: 8, weight: .bold, design: .rounded))
                                        .foregroundStyle(style == option ? FBTheme.cream : FBTheme.muted)
                                }
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .fbCard()

                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        FBLabel(title: "particles", symbol: "sparkles")
                        Spacer()
                        Toggle("", isOn: $particlesOn)
                            .labelsHidden()
                            .tint(FBTheme.accent)
                    }

                    if particlesOn {
                        PhotosPicker(selection: $particleItem, matching: .images) {
                            HStack(spacing: 8) {
                                Image(systemName: "sparkles")
                                Text(particleImage == nil ? "pick a particle png" : "change particle")
                            }
                            .font(.system(size: 13, weight: .heavy, design: .rounded))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 11)
                            .background(FBTheme.bgLift, in: Capsule())
                            .foregroundStyle(FBTheme.cream)
                            .overlay {
                                Capsule().strokeBorder(FBTheme.accent.opacity(0.25), lineWidth: 1)
                            }
                        }

                        ParticleDirectionPicker(direction: $particleSettings.direction)

                        ParticleSliderRow(title: "speed", value: $particleSettings.speed, range: 40...220, suffix: "pt/s")
                        ParticleSliderRow(title: "size", value: $particleSettings.size, range: 0.15...1.1, suffix: "x", decimals: 2)
                        ParticleSliderRow(title: "spread", value: $particleSettings.spreadDegrees, range: 0...120, suffix: "°")
                        ParticleSliderRow(title: "count", value: $particleSettings.count, range: 8...80, suffix: "")

                        Text("particles are written into the FLOATING layer, so they move above the photo and its caption. use a transparent png for clean edges.")
                            .font(.system(size: 10, weight: .medium, design: .rounded))
                            .foregroundStyle(FBTheme.muted)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .fbCard()

                Button {
                    save()
                } label: {
                    ButtonLabel(isSaving ? "building wallpaper..." : "build .tendies", symbol: isSaving ? "showMeProgressPlease" : "heart.fill")
                        .font(.system(size: 15, weight: .black, design: .rounded))
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.plain)
                .padding(.vertical, 14)
                .background(FBTheme.gradient, in: Capsule())
                .foregroundStyle(FBTheme.bg)
                .disabled(isSaving)

                Text("the editor flattens the photo and caption into one PNG, then writes your particle sprites as animated layers into the FLOATING layer. the result is a live .tendies, not a baked video.")
                    .font(.system(size: 10, weight: .medium, design: .rounded))
                    .foregroundStyle(FBTheme.muted)
                    .multilineTextAlignment(.center)
            }
            .padding(16)
        }
        .background(FBTheme.background)
        .navigationTitle("editor")
        .navigationBarTitleDisplayMode(.inline)
        .navigationDestination(item: $layeredProject) { project in
            LayeredEditorView(project: project)
        }
        .onChange(of: pickedItem) { _, newItem in
            guard let newItem else { return }
            Task {
                if let data = try? await newItem.loadTransferable(type: Data.self),
                   let loaded = UIImage(data: data) {
                    await MainActor.run {
                        image = loaded
                        zoom = 1.0
                        offsetX = 0
                        offsetY = 0
                    }
                }
            }
        }
        .onChange(of: particleItem) { _, newItem in
            guard let newItem else { return }
            Task {
                if let data = try? await newItem.loadTransferable(type: Data.self),
                   let loaded = UIImage(data: data) {
                    let prepared = ParticlePlanner.prepare(loaded)
                    await MainActor.run {
                        particleImage = prepared
                        particlesOn = true
                    }
                }
            }
        }
    }

    private func sliderRow(_ title: String, value: Binding<CGFloat>, range: ClosedRange<CGFloat>) -> some View {
        VStack(spacing: 4) {
            HStack {
                Text(title)
                    .font(.system(size: 11, weight: .semibold, design: .rounded))
                    .foregroundStyle(FBTheme.accentSoft)
                Spacer()
                Text(String(format: "%.2f", value.wrappedValue))
                    .font(.system(size: 9, weight: .medium, design: .monospaced))
                    .foregroundStyle(FBTheme.muted)
            }
            Slider(value: value, in: range)
                .tint(FBTheme.accent)
        }
    }

    private var layersCard: some View {
        VStack(alignment: .leading, spacing: 11) {
            HStack(spacing: 8) {
                FBLabel(title: "layers", symbol: "square.3.layers.3d")
                Spacer()
                NavigationLink(destination: LayeredProjectsView()) {
                    Text("all projects")
                        .font(.system(size: 10, weight: .bold, design: .rounded))
                        .foregroundStyle(FBTheme.accentSoft)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 5)
                        .background(FBTheme.bgLift, in: Capsule())
                }
                .buttonStyle(.plain)
            }

            Text("continue this photo as a layered project: add gifs and shapes, move layers between background, floating and foreground, and give lock, home and aod their own look. particles come along.")
                .font(.system(size: 11, weight: .medium, design: .rounded))
                .foregroundStyle(FBTheme.muted)
                .fixedSize(horizontal: false, vertical: true)

            Button {
                openInLayers()
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "square.3.layers.3d")
                    Text(isOpeningLayers ? "opening layers..." : "open photo in layers")
                }
                .font(.system(size: 13, weight: .heavy, design: .rounded))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
                .background(FBTheme.card, in: Capsule())
                .foregroundStyle(FBTheme.cream)
                .overlay {
                    Capsule().strokeBorder(FBTheme.accent.opacity(0.3), lineWidth: 1)
                }
            }
            .buttonStyle(.plain)
            .disabled(isOpeningLayers)
        }
        .fbCard()
    }

    private func openInLayers() {
        guard let image else {
            Alertinator.shared.alert(
                title: "pick a photo first",
                body: "the layer editor needs the photo that this wallpaper starts from."
            )
            return
        }
        if particlesOn && particleImage == nil {
            Alertinator.shared.alert(
                title: "pick a particle png",
                body: "particles are switched on, but there is no sprite yet. choose a transparent png or turn particles off."
            )
            return
        }
        guard !isOpeningLayers else { return }

        isOpeningLayers = true
        FBHUD.shared.begin("opening photo in layers", lines: [
            "flattening the photo at 3x",
            particlesOn ? "carrying particle settings over" : "no particles",
            "creating a layered project"
        ])

        let canvas = StaticWallpaperCanvas(
            image: image,
            caption: caption,
            style: style,
            zoom: zoom,
            offsetX: offsetX,
            offsetY: offsetY,
            width: 393,
            height: 852
        )

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
            defer { isOpeningLayers = false }
            let renderer = ImageRenderer(content: canvas)
            renderer.scale = 3.0
            guard let rendered = renderer.uiImage, let data = rendered.pngData() else {
                let message = "the photo could not be converted to a layer image."
                FBHUD.shared.fail(message) {
                    Alertinator.shared.alert(title: "layers failed", body: message)
                }
                return
            }

            let store = LayeredProjectStore.shared
            let projectName = caption.trimmingCharacters(in: .whitespacesAndNewlines)
            var project = store.create(name: projectName.isEmpty ? "photo layers" : projectName)

            guard let imported = store.importPhoto(data: data, into: project) else {
                store.delete(project)
                let message = store.lastError ?? "the photo could not be added to the project."
                FBHUD.shared.fail(message) {
                    Alertinator.shared.alert(title: "layers failed", body: message)
                }
                return
            }

            project.layers = [
                FBLayer(
                    name: "photo",
                    kind: .photo,
                    view: .background,
                    assetName: imported.name,
                    centerX: 195,
                    centerY: 422,
                    width: 390,
                    height: 844
                )
            ]

            if particlesOn, let particleImage, let png = particleImage.pngData(),
               let particleName = store.importParticle(data: png, into: project) {
                project.particleSpriteName = particleName
                project.particleSettings = particleSettings
            }

            store.save(project)
            Haptic.shared.play(.soft)
            FBHUD.shared.complete(lines: [
                "[ok] photo layer ready",
                project.particleSpriteName != nil ? "[ok] particles ready" : "[ok] no particles",
                "[ok] layer editor ready"
            ], acceptLabel: "open layers") {
                layeredProject = project
            }
        }
    }

    private func save() {
        guard let image else {
            Alertinator.shared.alert(title: "pick a photo first", body: "the editor needs an image to build a wallpaper.")
            return
        }
        if particlesOn && particleImage == nil {
            Alertinator.shared.alert(
                title: "pick a particle png",
                body: "particles are switched on, but there is no sprite yet. choose a transparent png or turn particles off."
            )
            return
        }

        isSaving = true
        var lines = ["flattening preview at 3x"]
        if particlesOn {
            lines.append("plotting \(Int(particleSettings.count.rounded())) particle layers")
        } else {
            lines.append("wrapping static background")
        }
        lines.append("validating .tendies archive")
        FBHUD.shared.begin("rendering wallpaper", lines: lines)

        let canvas = StaticWallpaperCanvas(
            image: image,
            caption: caption,
            style: style,
            zoom: zoom,
            offsetX: offsetX,
            offsetY: offsetY,
            width: 393,
            height: 852
        )

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
            defer { isSaving = false }
            let renderer = ImageRenderer(content: canvas)
            renderer.scale = 3.0
            guard let rendered = renderer.uiImage else {
                let message = "the preview could not be converted to an image."
                FBHUD.shared.fail(message) {
                    Alertinator.shared.alert(title: "render failed", body: message)
                }
                return
            }
            do {
                let name = caption.isEmpty ? "femboycustomise edit" : caption
                let url = try TendiesBuilder.buildStatic(
                    image: rendered,
                    name: name,
                    particleImage: particlesOn ? particleImage : nil,
                    particles: particlesOn ? particleSettings : nil
                )
                guard let object = pbHandler.makeObjectFromTendies(at: url) else {
                    let message = "the .tendies was built but PosterBoard could not read it."
                    FBHUD.shared.fail(message) {
                        Alertinator.shared.alert(title: "posterboard rejected it", body: message)
                    }
                    return
                }
                PosterBoardService.shared.addObject(object)
                Haptic.shared.play(.soft)
                FBHUD.shared.complete(lines: [
                    particlesOn ? "[ok] photo + particles rendered" : "[ok] static wallpaper rendered",
                    "[ok] available in the wallpapers tab"
                ], acceptLabel: "nice") {
                    Alertinator.shared.alert(
                        title: "wallpaper added",
                        body: "it is in the wallpapers tab now. select it and hit apply when you're ready."
                    )
                }
            } catch {
                FBHUD.shared.fail(error.localizedDescription) {
                    Alertinator.shared.alert(title: "build failed", body: error.localizedDescription)
                }
            }
        }
    }
}
