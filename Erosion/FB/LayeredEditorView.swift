//
//  LayeredEditorView.swift
//  femboycustomise
//
//  Native layer editor for LayeredAnimation wallpapers. Photos, GIFs and
//  rounded shapes can be placed on the 390 x 844 canvas and adjusted per state
//  (Locked / Unlock / Sleep).
//

import PhotosUI
import SwiftUI
import UIKit

// MARK: - project list

struct LayeredProjectsView: View {
    @ObservedObject private var store = LayeredProjectStore.shared

    @State private var showNewProject = false
    @State private var newName = ""

    private let columns = [
        GridItem(.flexible(), spacing: 12),
        GridItem(.flexible(), spacing: 12)
    ]

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                header

                Button {
                    newName = ""
                    showNewProject = true
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "plus")
                        Text("new layered project")
                    }
                    .font(.system(size: 14, weight: .heavy, design: .rounded))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 13)
                    .background(FBTheme.gradient, in: Capsule())
                    .foregroundStyle(FBTheme.bg)
                }
                .buttonStyle(.plain)

                if store.projects.isEmpty {
                    emptyState
                } else {
                    LazyVGrid(columns: columns, spacing: 12) {
                        ForEach(store.projects) { project in
                            NavigationLink {
                                LayeredEditorView(project: project)
                            } label: {
                                projectCard(project)
                            }
                            .buttonStyle(.plain)
                            .contextMenu {
                                Button(role: .destructive) {
                                    store.delete(project)
                                } label: {
                                    Label("delete", systemImage: "trash")
                                }
                            }
                        }
                    }
                }

                Text("layers can be photos, gifs or rounded shapes. put them in BACKGROUND, FLOATING or FOREGROUND, then give each layer its own lock, home and always-on look.")
                    .font(.system(size: 10, weight: .medium, design: .rounded))
                    .foregroundStyle(FBTheme.muted)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 10)
            }
            .padding(16)
        }
        .background(FBTheme.background)
        .navigationTitle("layers")
        .navigationBarTitleDisplayMode(.inline)
        .alert("new layered project", isPresented: $showNewProject) {
            TextField("name", text: $newName)
            Button("create") {
                _ = store.create(name: newName)
            }
            Button("cancel", role: .cancel) {}
        } message: {
            Text("you can rename it later.")
        }
    }

    private var header: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text("layers")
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
            Text("no layered projects yet")
                .font(.system(size: 20, weight: .black, design: .rounded))
                .foregroundStyle(FBTheme.cream)
            Text("start with a photo, a gif or a simple shape. everything stays editable.")
                .font(.system(size: 13, weight: .medium, design: .rounded))
                .foregroundStyle(FBTheme.muted)
                .multilineTextAlignment(.center)
        }
        .fbCard(padding: 20, radius: 28)
    }

    private func projectCard(_ project: FBLayeredProject) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            Group {
                if let preview = previewImage(for: project) {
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
                Text("layered")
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

    private func previewImage(for project: FBLayeredProject) -> UIImage? {
        for layer in project.layers {
            if let image = store.image(for: project, assetName: layer.previewAssetName) {
                return image
            }
        }
        return store.image(for: project, assetName: project.particleSpriteName)
    }
}

// MARK: - editor

struct LayeredEditorView: View {
    @ObservedObject private var store = LayeredProjectStore.shared
    @State private var project: FBLayeredProject
    @State private var previewState: FBLayerState = .locked
    @State private var selectedID: UUID?
    @State private var photoItem: PhotosPickerItem?
    @State private var gifItem: PhotosPickerItem?
    @State private var particleItem: PhotosPickerItem?
    @State private var isBuilding = false

    init(project: FBLayeredProject) {
        _project = State(initialValue: project)
        _selectedID = State(initialValue: project.layers.first?.id)
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                canvasCard
                statePicker
                projectCard
                addRow
                particlesCard
                layerStrip

                if let layer = selectedLayer {
                    inspector(for: layer)
                } else {
                    selectionHint
                }

                buildButton
            }
            .padding(16)
        }
        .background(FBTheme.background)
        .navigationTitle(project.name)
        .navigationBarTitleDisplayMode(.inline)
        .onChange(of: project) { _, newValue in
            store.save(newValue)
        }
        .onDisappear {
            store.save(project)
        }
        .onChange(of: photoItem) { _, item in
            guard let item else { return }
            Task {
                guard let data = try? await item.loadTransferable(type: Data.self) else {
                    await MainActor.run { photoItem = nil }
                    return
                }
                await MainActor.run {
                    defer { photoItem = nil }
                    guard let result = store.importPhoto(data: data, into: project) else {
                        Alertinator.shared.alert(
                            title: "photo failed",
                            body: store.lastError ?? "that image could not be added."
                        )
                        return
                    }
                    addPhoto(result)
                }
            }
        }
        .onChange(of: gifItem) { _, item in
            guard let item else { return }
            Task {
                guard let data = try? await item.loadTransferable(type: Data.self) else {
                    await MainActor.run { gifItem = nil }
                    return
                }
                await MainActor.run {
                    defer { gifItem = nil }
                    guard let result = store.importGIF(data: data, into: project) else {
                        Alertinator.shared.alert(
                            title: "gif failed",
                            body: store.lastError ?? "that gif could not be added."
                        )
                        return
                    }
                    addGIF(result)
                }
            }
        }
        .onChange(of: particleItem) { _, item in
            guard let item else { return }
            Task {
                guard let data = try? await item.loadTransferable(type: Data.self) else {
                    await MainActor.run { particleItem = nil }
                    return
                }
                await MainActor.run {
                    defer { particleItem = nil }
                    guard let name = store.importParticle(data: data, into: project) else {
                        Alertinator.shared.alert(
                            title: "particle failed",
                            body: store.lastError ?? "that particle image could not be added."
                        )
                        return
                    }
                    if project.particleSettings == nil {
                        project.particleSettings = ParticleSettings()
                    }
                    project.particleSpriteName = name
                }
            }
        }
    }

    private var canvasCard: some View {
        LayerCanvasView(
            project: project,
            state: previewState,
            selectedID: selectedID,
            store: store,
            particleImage: store.image(for: project, assetName: project.particleSpriteName),
            particleSettings: project.particleSettings ?? ParticleSettings(),
            onSelect: { selectedID = $0 },
            onMove: { id, center in
                guard let index = project.layers.firstIndex(where: { $0.id == id }) else { return }
                project.layers[index].centerX = min(390, max(0, Double(center.x)))
                project.layers[index].centerY = min(844, max(0, Double(center.y)))
            }
        )
        .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 26, style: .continuous)
                .strokeBorder(FBTheme.accent.opacity(0.28), lineWidth: 1)
        }
    }

    private var statePicker: some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack {
                Text("preview state")
                    .font(.system(size: 10, weight: .bold, design: .rounded))
                    .foregroundStyle(FBTheme.accentSoft)
                Spacer()
                Text(previewState.longTitle)
                    .font(.system(size: 9, weight: .medium, design: .monospaced))
                    .foregroundStyle(FBTheme.muted)
            }
            Picker("state", selection: $previewState) {
                ForEach(FBLayerState.allCases) { state in
                    Text(state.title).tag(state)
                }
            }
            .pickerStyle(.segmented)
        }
        .fbCard(padding: 12, radius: 18)
    }

    private var projectCard: some View {
        VStack(alignment: .leading, spacing: 9) {
            FBLabel(title: "project", symbol: "square.3.layers.3d")
            TextField("project name", text: $project.name)
                .font(.system(size: 14, weight: .semibold, design: .rounded))
                .padding(11)
                .background(FBTheme.bgLift, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            ColorPicker("canvas color", selection: Binding(
                get: { project.background.swiftUIColor },
                set: { project.background = FBColor($0) }
            ))
            .font(.system(size: 12, weight: .semibold, design: .rounded))
        }
        .fbCard(padding: 14, radius: 20)
    }

    private var addRow: some View {
        HStack(spacing: 8) {
            PhotosPicker(selection: $photoItem, matching: .images) {
                addTile("photo", "photo.fill")
            }
            .buttonStyle(.plain)

            PhotosPicker(selection: $gifItem, matching: .images) {
                addTile("gif", "rectangle.stack.fill")
            }
            .buttonStyle(.plain)

            Button {
                addShape()
            } label: {
                addTile("shape", "square.on.circle")
            }
            .buttonStyle(.plain)
        }
    }

    private func addTile(_ title: String, _ symbol: String) -> some View {
        VStack(spacing: 6) {
            Image(systemName: symbol)
                .font(.system(size: 17, weight: .bold))
                .foregroundStyle(FBTheme.accent)
            Text(title)
                .font(.system(size: 11, weight: .heavy, design: .rounded))
                .foregroundStyle(FBTheme.cream)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 11)
        .background(FBTheme.card.opacity(0.78), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .strokeBorder(FBTheme.accent.opacity(0.18), lineWidth: 1)
        }
    }

    private var particlesCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                FBLabel(title: "particles", symbol: "sparkles")
                Spacer()
                if project.particleSpriteName != nil {
                    Button {
                        project.particleSpriteName = nil
                    } label: {
                        Text("remove")
                            .font(.system(size: 10, weight: .bold, design: .rounded))
                            .foregroundStyle(FBTheme.accentSoft)
                            .padding(.horizontal, 9)
                            .padding(.vertical, 5)
                            .background(FBTheme.bgLift, in: Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }

            PhotosPicker(selection: $particleItem, matching: .images) {
                HStack(spacing: 8) {
                    Image(systemName: "sparkles")
                    Text(project.particleSpriteName == nil ? "pick a particle png" : "change particle")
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
            .buttonStyle(.plain)

            if let sprite = store.image(for: project, assetName: project.particleSpriteName) {
                ParticleLayerPreview(
                    image: sprite,
                    settings: project.particleSettings ?? ParticleSettings()
                )
                .frame(height: 150)
                .background(project.background.swiftUIColor)
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .strokeBorder(FBTheme.accent.opacity(0.18), lineWidth: 1)
                }

                ParticleDirectionPicker(direction: particleDirectionBinding)
                ParticleSliderRow(
                    title: "speed",
                    value: particleBinding(\.speed),
                    range: 40...220,
                    suffix: "pt/s"
                )
                ParticleSliderRow(
                    title: "size",
                    value: particleBinding(\.size),
                    range: 0.15...1.1,
                    suffix: "x",
                    decimals: 2
                )
                ParticleSliderRow(
                    title: "spread",
                    value: particleBinding(\.spreadDegrees),
                    range: 0...120,
                    suffix: "°"
                )
                ParticleSliderRow(
                    title: "count",
                    value: particleBinding(\.count),
                    range: 8...80
                )

                Text("particles are written into the FLOATING view above the photo and below the foreground layers, same as the photo editor.")
                    .font(.system(size: 10, weight: .medium, design: .rounded))
                    .foregroundStyle(FBTheme.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .fbCard()
    }

    private var particleDirectionBinding: Binding<ParticleDirection> {
        Binding(
            get: { (project.particleSettings ?? ParticleSettings()).direction },
            set: { newValue in
                var settings = project.particleSettings ?? ParticleSettings()
                settings.direction = newValue
                project.particleSettings = settings
            }
        )
    }

    private func particleBinding(
        _ keyPath: WritableKeyPath<ParticleSettings, Double>
    ) -> Binding<Double> {
        Binding(
            get: { (project.particleSettings ?? ParticleSettings())[keyPath: keyPath] },
            set: { newValue in
                var settings = project.particleSettings ?? ParticleSettings()
                settings[keyPath: keyPath] = newValue
                project.particleSettings = settings
            }
        )
    }

    @ViewBuilder
    private var layerStrip: some View {
        if project.layers.isEmpty {
            Text("add a photo, a gif or a shape to start.")
                .font(.system(size: 11, weight: .medium, design: .rounded))
                .foregroundStyle(FBTheme.muted)
                .frame(maxWidth: .infinity, alignment: .center)
                .padding(.vertical, 8)
        } else {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(project.layers) { layer in
                        layerChip(layer)
                    }
                }
                .padding(.vertical, 2)
            }
        }
    }

    private func layerChip(_ layer: FBLayer) -> some View {
        Button {
            selectedID = layer.id
        } label: {
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 5) {
                    Image(systemName: layer.kind.symbol)
                        .font(.system(size: 10, weight: .bold))
                    Text(layer.name)
                        .font(.system(size: 11, weight: .heavy, design: .rounded))
                        .lineLimit(1)
                }
                Text("\(layer.view.title) · \(layer.kind.title)")
                    .font(.system(size: 8, weight: .medium, design: .monospaced))
                    .lineLimit(1)
                    .opacity(0.7)
            }
            .foregroundStyle(selectedID == layer.id ? FBTheme.bg : FBTheme.cream)
            .padding(.horizontal, 11)
            .padding(.vertical, 8)
            .background(
                selectedID == layer.id ? AnyShapeStyle(FBTheme.gradient) : AnyShapeStyle(FBTheme.card),
                in: RoundedRectangle(cornerRadius: 14, style: .continuous)
            )
        }
        .buttonStyle(.plain)
    }

    private var selectionHint: some View {
        VStack(spacing: 8) {
            Image(systemName: "hand.tap.fill")
                .font(.title3)
                .foregroundStyle(FBTheme.accentSoft)
            Text("select a layer to edit its position, size and state.")
                .font(.system(size: 11, weight: .medium, design: .rounded))
                .foregroundStyle(FBTheme.muted)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .fbCard(padding: 16, radius: 20)
    }

    private func inspector(for layer: FBLayer) -> some View {
        VStack(alignment: .leading, spacing: 13) {
            HStack(spacing: 8) {
                Image(systemName: layer.kind.symbol)
                    .foregroundStyle(FBTheme.accent)
                FBLabel(title: "layer", symbol: "slider.horizontal.3")
                Spacer()
                Text(layer.kind.title)
                    .font(.system(size: 9, weight: .bold, design: .monospaced))
                    .foregroundStyle(FBTheme.muted)
            }

            TextField("name", text: nameBinding)
                .font(.system(size: 13, weight: .semibold, design: .rounded))
                .padding(10)
                .background(FBTheme.bgLift, in: RoundedRectangle(cornerRadius: 12, style: .continuous))

            Picker("view", selection: viewBinding) {
                ForEach(FBLayerView.allCases) { view in
                    Text(view.title).tag(view)
                }
            }
            .pickerStyle(.segmented)

            if layer.kind == .shape {
                Picker("shape", selection: shapeBinding) {
                    ForEach(FBShapeStyle.allCases) { shape in
                        Text(shape.title).tag(shape)
                    }
                }
                .pickerStyle(.segmented)
                ColorPicker("fill", selection: fillBinding)
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
            }

            sliderRow("x", value: doubleBinding(\.centerX, fallback: 195), in: 0...390)
            sliderRow("y", value: doubleBinding(\.centerY, fallback: 422), in: 0...844)
            sliderRow("width", value: doubleBinding(\.width, fallback: 180), in: 20...390)
            sliderRow("height", value: doubleBinding(\.height, fallback: 180), in: 20...844)
            sliderRow("rotation", value: doubleBinding(\.rotation, fallback: 0), in: -180...180)
            sliderRow("opacity", value: doubleBinding(\.opacity, fallback: 1), in: 0...1, format: "%.2f")
            sliderRow("corner radius", value: doubleBinding(\.cornerRadius, fallback: 0), in: 0...190)
            sliderRow("border", value: doubleBinding(\.borderWidth, fallback: 0), in: 0...20)
            if layer.borderWidth > 0 {
                ColorPicker("border color", selection: borderColorBinding)
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
            }

            HStack(spacing: 8) {
                Button {
                    duplicateSelected()
                } label: {
                    Label("duplicate", systemImage: "plus.square.on.square")
                }
                .buttonStyle(.plain)
                .font(.system(size: 11, weight: .bold, design: .rounded))
                .foregroundStyle(FBTheme.cream)
                .padding(.horizontal, 11)
                .padding(.vertical, 8)
                .background(FBTheme.bgLift, in: Capsule())

                Button {
                    deleteSelected()
                } label: {
                    Label("delete", systemImage: "trash")
                }
                .buttonStyle(.plain)
                .font(.system(size: 11, weight: .bold, design: .rounded))
                .foregroundStyle(FBTheme.cream)
                .padding(.horizontal, 11)
                .padding(.vertical, 8)
                .background(FBTheme.bgLift, in: Capsule())

                Spacer()

                Button {
                    moveSelected(by: 1)
                } label: {
                    Image(systemName: "arrow.up")
                }
                .buttonStyle(.plain)
                .foregroundStyle(FBTheme.cream)
                .padding(8)
                .background(FBTheme.bgLift, in: Circle())

                Button {
                    moveSelected(by: -1)
                } label: {
                    Image(systemName: "arrow.down")
                }
                .buttonStyle(.plain)
                .foregroundStyle(FBTheme.cream)
                .padding(8)
                .background(FBTheme.bgLift, in: Circle())
            }

            Divider()
                .overlay(FBTheme.accent.opacity(0.15))

            stateInspector(for: layer)
        }
        .fbCard(padding: 14, radius: 22)
    }

    private func stateInspector(for layer: FBLayer) -> some View {
        let values = layer.stateValues(previewState)
        return VStack(alignment: .leading, spacing: 11) {
            HStack(spacing: 8) {
                Image(systemName: previewState == .sleep ? "moon.zzz.fill" : "moon.stars.fill")
                    .foregroundStyle(FBTheme.accent)
                FBLabel(title: "state · \(previewState.longTitle)", symbol: "switch.2")
            }

            Toggle("hide in this state", isOn: hiddenBinding)
                .font(.system(size: 12, weight: .semibold, design: .rounded))
                .tint(FBTheme.accent)

            Toggle("override opacity", isOn: opacityOverrideBinding)
                .font(.system(size: 12, weight: .semibold, design: .rounded))
                .tint(FBTheme.accent)
            if values.opacity != nil {
                sliderRow("state opacity", value: stateOpacityBinding, in: 0...1, format: "%.2f")
            }

            sliderRow("offset x", value: stateOffsetXBinding, in: -390...390)
            sliderRow("offset y", value: stateOffsetYBinding, in: -844...844)
            sliderRow("scale", value: stateScaleBinding, in: 0.2...3, format: "%.2f")
            sliderRow("state rotation", value: stateRotationBinding, in: -180...180)
        }
        .padding(.top, 2)
    }

    private var buildButton: some View {
        Button {
            build()
        } label: {
            HStack(spacing: 8) {
                Image(systemName: "square.and.arrow.up.fill")
                Text(isBuilding ? "building..." : "build wallpaper")
            }
            .font(.system(size: 14, weight: .heavy, design: .rounded))
            .frame(maxWidth: .infinity)
            .padding(.vertical, 13)
            .background(FBTheme.gradient, in: Capsule())
            .foregroundStyle(FBTheme.bg)
            .opacity(project.layers.isEmpty || isBuilding ? 0.45 : 1)
        }
        .buttonStyle(.plain)
        .disabled(project.layers.isEmpty || isBuilding)
    }

    private func sliderRow(
        _ title: String,
        value: Binding<Double>,
        in range: ClosedRange<Double>,
        format: String = "%.0f"
    ) -> some View {
        VStack(spacing: 3) {
            HStack {
                Text(title)
                    .font(.system(size: 10, weight: .semibold, design: .rounded))
                    .foregroundStyle(FBTheme.accentSoft)
                Spacer()
                Text(String(format: format, value.wrappedValue))
                    .font(.system(size: 9, weight: .medium, design: .monospaced))
                    .foregroundStyle(FBTheme.muted)
            }
            Slider(value: value, in: range)
                .tint(FBTheme.accent)
        }
    }

    // MARK: - selection

    private var selectedIndex: Int? {
        guard let selectedID else { return nil }
        return project.layers.firstIndex { $0.id == selectedID }
    }

    private var selectedLayer: FBLayer? {
        guard let index = selectedIndex else { return nil }
        return project.layers[index]
    }

    private func updateSelected(_ mutate: (inout FBLayer) -> Void) {
        guard let index = selectedIndex else { return }
        mutate(&project.layers[index])
    }

    private func updateState(_ mutate: (inout FBStateValues) -> Void) {
        guard let index = selectedIndex else { return }
        var values = project.layers[index].stateValues(previewState)
        mutate(&values)
        project.layers[index].states[previewState.rawValue] = values
    }

    private var nameBinding: Binding<String> {
        Binding(
            get: { selectedLayer?.name ?? "" },
            set: { newValue in updateSelected { $0.name = newValue } }
        )
    }

    private var viewBinding: Binding<FBLayerView> {
        Binding(
            get: { selectedLayer?.view ?? .floating },
            set: { newValue in updateSelected { $0.view = newValue } }
        )
    }

    private var shapeBinding: Binding<FBShapeStyle> {
        Binding(
            get: { selectedLayer?.shape ?? .rounded },
            set: { newValue in updateSelected { $0.shape = newValue } }
        )
    }

    private var fillBinding: Binding<Color> {
        Binding(
            get: { selectedLayer?.fill.swiftUIColor ?? FBTheme.accent },
            set: { newValue in updateSelected { $0.fill = FBColor(newValue) } }
        )
    }

    private var borderColorBinding: Binding<Color> {
        Binding(
            get: { selectedLayer?.borderColor.swiftUIColor ?? FBTheme.accent },
            set: { newValue in updateSelected { $0.borderColor = FBColor(newValue) } }
        )
    }

    private func doubleBinding(_ keyPath: WritableKeyPath<FBLayer, Double>, fallback: Double) -> Binding<Double> {
        Binding(
            get: { selectedLayer?[keyPath: keyPath] ?? fallback },
            set: { newValue in updateSelected { $0[keyPath: keyPath] = newValue } }
        )
    }

    private var hiddenBinding: Binding<Bool> {
        Binding(
            get: { selectedLayer?.stateValues(previewState).hidden ?? false },
            set: { newValue in updateState { $0.hidden = newValue } }
        )
    }

    private var opacityOverrideBinding: Binding<Bool> {
        Binding(
            get: { selectedLayer?.stateValues(previewState).opacity != nil },
            set: { newValue in
                let base = selectedLayer?.opacity ?? 1
                updateState { $0.opacity = newValue ? base : nil }
            }
        )
    }

    private var stateOpacityBinding: Binding<Double> {
        Binding(
            get: { selectedLayer?.stateValues(previewState).opacity ?? selectedLayer?.opacity ?? 1 },
            set: { newValue in updateState { $0.opacity = newValue } }
        )
    }

    private var stateOffsetXBinding: Binding<Double> {
        Binding(
            get: { selectedLayer?.stateValues(previewState).offsetX ?? 0 },
            set: { newValue in updateState { $0.offsetX = newValue } }
        )
    }

    private var stateOffsetYBinding: Binding<Double> {
        Binding(
            get: { selectedLayer?.stateValues(previewState).offsetY ?? 0 },
            set: { newValue in updateState { $0.offsetY = newValue } }
        )
    }

    private var stateScaleBinding: Binding<Double> {
        Binding(
            get: { selectedLayer?.stateValues(previewState).scale ?? 1 },
            set: { newValue in updateState { $0.scale = newValue } }
        )
    }

    private var stateRotationBinding: Binding<Double> {
        Binding(
            get: { selectedLayer?.stateValues(previewState).rotation ?? 0 },
            set: { newValue in updateState { $0.rotation = newValue } }
        )
    }

    // MARK: - actions

    private func addPhoto(_ result: (name: String, size: CGSize)) {
        let fitted = fittedSize(result.size)
        let layer = FBLayer(
            name: "photo",
            kind: .photo,
            view: .background,
            assetName: result.name,
            centerX: 195,
            centerY: 422,
            width: Double(fitted.width),
            height: Double(fitted.height)
        )
        project.layers.append(layer)
        selectedID = layer.id
        Haptic.shared.play(.soft)
    }

    private func addGIF(_ result: (prefix: String, frames: Int, fps: Double, size: CGSize)) {
        let fitted = fittedSize(result.size)
        let layer = FBLayer(
            name: "gif",
            kind: .gif,
            view: .floating,
            assetName: result.prefix,
            frameCount: result.frames,
            fps: result.fps,
            centerX: 195,
            centerY: 422,
            width: Double(fitted.width),
            height: Double(fitted.height)
        )
        project.layers.append(layer)
        selectedID = layer.id
        Haptic.shared.play(.soft)
    }

    private func addShape() {
        var layer = FBLayer(
            name: "shape",
            kind: .shape,
            view: .floating,
            centerX: 195,
            centerY: 422,
            width: 180,
            height: 180
        )
        layer.fill = .silver
        layer.shape = .rounded
        layer.cornerRadius = 36
        project.layers.append(layer)
        selectedID = layer.id
        Haptic.shared.play(.soft)
    }

    private func fittedSize(_ size: CGSize, maxWidth: Double = 330, maxHeight: Double = 620) -> CGSize {
        let width = max(Double(size.width), 1)
        let height = max(Double(size.height), 1)
        let ratio = min(2, maxWidth / width, maxHeight / height)
        return CGSize(width: CGFloat(width * ratio), height: CGFloat(height * ratio))
    }

    private func duplicateSelected() {
        guard let index = selectedIndex else { return }
        var copy = project.layers[index]
        copy.id = UUID()
        copy.name = "\(copy.name) copy"
        copy.centerX = min(390, copy.centerX + 20)
        copy.centerY = min(844, copy.centerY + 20)
        project.layers.insert(copy, at: index + 1)
        selectedID = copy.id
    }

    private func deleteSelected() {
        guard let index = selectedIndex else { return }
        project.layers.remove(at: index)
        if project.layers.indices.contains(index) {
            selectedID = project.layers[index].id
        } else {
            selectedID = project.layers.last?.id
        }
    }

    private func moveSelected(by delta: Int) {
        guard let index = selectedIndex else { return }
        let target = index + delta
        guard project.layers.indices.contains(target) else { return }
        project.layers.swapAt(index, target)
    }

    private func build() {
        guard (!project.layers.isEmpty || project.particleSpriteName != nil), !isBuilding else { return }
        isBuilding = true
        var lines = ["writing \(project.layers.count) layer\(project.layers.count == 1 ? "" : "s")"]
        if project.particleSpriteName != nil {
            lines.append("plotting \(Int((project.particleSettings ?? ParticleSettings()).count.rounded())) particle layers")
        }
        lines.append("syncing lock / home / aod states")
        lines.append("validating .tendies archive")
        FBHUD.shared.begin("building layered wallpaper", lines: lines)

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
            defer { isBuilding = false }
            do {
                store.save(project)
                let url = try store.build(project)
                guard let object = pbHandler.makeObjectFromTendies(at: url) else {
                    throw NSError(
                        domain: "femboycustomise",
                        code: 1,
                        userInfo: [NSLocalizedDescriptionKey: "posterboard could not read the .tendies."]
                    )
                }
                PosterBoardService.shared.addObject(object)
                Haptic.shared.play(.soft)
                FBHUD.shared.complete(lines: [
                    "[ok] \(project.layers.count) layers rendered",
                    project.particleSpriteName != nil ? "[ok] particles rendered" : "[ok] no particles",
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

// MARK: - canvas

private struct LayerCanvasView: View {
    let project: FBLayeredProject
    let state: FBLayerState
    let selectedID: UUID?
    let store: LayeredProjectStore
    let particleImage: UIImage?
    let particleSettings: ParticleSettings
    let onSelect: (UUID) -> Void
    let onMove: (UUID, CGPoint) -> Void

    @State private var dragOrigins: [UUID: CGPoint] = [:]

    var body: some View {
        GeometryReader { geo in
            let scale = geo.size.width / 390
            ZStack(alignment: .topLeading) {
                project.background.swiftUIColor

                ForEach(project.layers) { layer in
                    let values = layer.stateValues(state)
                    let center = layer.effectiveCenter(for: state)
                    let rotation = layer.effectiveRotation(for: state)
                    let effectiveOpacity = values.hidden ? 0.15 : (values.opacity ?? layer.opacity)

                    LayerRenderView(layer: layer, project: project, store: store)
                        .frame(width: CGFloat(layer.width) * scale, height: CGFloat(layer.height) * scale)
                        .opacity(effectiveOpacity)
                        .scaleEffect(CGFloat(values.scale))
                        .rotationEffect(.degrees(rotation))
                        .position(x: center.x * scale, y: center.y * scale)
                        .contentShape(Rectangle())
                        .onTapGesture {
                            onSelect(layer.id)
                        }
                        .gesture(
                            DragGesture(minimumDistance: 8)
                                .onChanged { value in
                                    onSelect(layer.id)
                                    if dragOrigins[layer.id] == nil {
                                        dragOrigins[layer.id] = CGPoint(x: CGFloat(layer.centerX), y: CGFloat(layer.centerY))
                                    }
                                    guard let origin = dragOrigins[layer.id] else { return }
                                    onMove(
                                        layer.id,
                                        CGPoint(
                                            x: origin.x + value.translation.width / max(scale, 0.01),
                                            y: origin.y + value.translation.height / max(scale, 0.01)
                                        )
                                    )
                                }
                                .onEnded { _ in
                                    dragOrigins[layer.id] = nil
                                }
                        )

                    if selectedID == layer.id {
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .stroke(
                                FBTheme.accent,
                                style: StrokeStyle(lineWidth: 1.4, dash: [5, 3])
                            )
                            .frame(width: CGFloat(layer.width) * scale, height: CGFloat(layer.height) * scale)
                            .scaleEffect(CGFloat(values.scale))
                            .rotationEffect(.degrees(rotation))
                            .position(x: center.x * scale, y: center.y * scale)
                            .allowsHitTesting(false)
                    }
                }

                if let particleImage {
                    ParticleLayerPreview(image: particleImage, settings: particleSettings)
                        .allowsHitTesting(false)
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
            .clipped()
        }
        .aspectRatio(390.0 / 844.0, contentMode: .fit)
    }
}

private struct LayerRenderView: View {
    let layer: FBLayer
    let project: FBLayeredProject
    let store: LayeredProjectStore

    var body: some View {
        Group {
            switch layer.kind {
            case .photo, .gif:
                if let image = store.image(for: project, assetName: layer.previewAssetName) {
                    Image(uiImage: image)
                        .resizable()
                } else {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(FBTheme.card)
                        .overlay {
                            Image(systemName: layer.kind.symbol)
                                .foregroundStyle(FBTheme.muted)
                        }
                }
            case .shape:
                RoundedRectangle(cornerRadius: CGFloat(layer.effectiveCornerRadius), style: .continuous)
                    .fill(layer.fill.swiftUIColor)
            }
        }
        .overlay {
            if layer.borderWidth > 0 {
                RoundedRectangle(cornerRadius: CGFloat(layer.effectiveCornerRadius), style: .continuous)
                    .strokeBorder(layer.borderColor.swiftUIColor, lineWidth: CGFloat(layer.borderWidth))
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: CGFloat(layer.effectiveCornerRadius), style: .continuous))
    }
}
