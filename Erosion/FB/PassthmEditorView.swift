//
//  PassthmEditorView.swift
//  femboycustomise
//
//  The passcode editor: one photo, twelve keys, white + mask appearances.
//

import PhotosUI
import SwiftUI
import UIKit

enum PasscodeKeyShape: String, CaseIterable, Identifiable {
    case circle
    case rounded

    var id: String { rawValue }
    var title: String { self == .circle ? "circles" : "rounded" }
}

enum PasscodeFillMode: String, CaseIterable, Identifiable {
    case single
    case slice

    var id: String { rawValue }
    var title: String { self == .single ? "single key" : "cut 3×4" }
}

enum PasscodeLabelMode: String, CaseIterable, Identifiable {
    case full
    case digits
    case none

    var id: String { rawValue }
    var title: String {
        switch self {
        case .full: return "full"
        case .digits: return "digits"
        case .none: return "off"
        }
    }
}

enum PasscodeAppearance: String, CaseIterable {
    case white
    case mask

    var fileSuffix: String { rawValue }
}

struct PasscodeKeySettings {
    var shape: PasscodeKeyShape = .circle
    var fillMode: PasscodeFillMode = .single
    var labels: PasscodeLabelMode = .full
    var zoom: CGFloat = 1.0
    var offsetX: CGFloat = 0
    var offsetY: CGFloat = 0
}

struct PassthmEditorView: View {
    @State private var pickedItem: PhotosPickerItem?
    @State private var image: UIImage?
    @State private var name = "photo keys"
    @State private var settings = PasscodeKeySettings()
    @State private var isWorking = false

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                intro

                VStack(spacing: 12) {
                    PasscodeKeypadPreview(image: image, settings: settings)
                        .padding(.horizontal, 8)

                    Text(image == nil
                         ? "no photo yet — these are the plain circle keys. pick a photo to fill them."
                         : "preview uses the white appearance. the saved theme also includes a light mask for light mode.")
                        .font(.system(size: 9, weight: .medium, design: .monospaced))
                        .foregroundStyle(FBTheme.muted)
                        .multilineTextAlignment(.center)
                }
                .fbCard(padding: 16, radius: 28)

                PhotosPicker(selection: $pickedItem, matching: .images) {
                    HStack(spacing: 8) {
                        Image(systemName: "photo.badge.plus")
                        Text(image == nil ? "pick a photo or png" : "change photo")
                    }
                    .font(.system(size: 14, weight: .heavy, design: .rounded))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 13)
                    .background(FBTheme.card, in: Capsule())
                    .foregroundStyle(FBTheme.cream)
                    .overlay {
                        Capsule().strokeBorder(FBTheme.accent.opacity(0.25), lineWidth: 1)
                    }
                }

                VStack(alignment: .leading, spacing: 14) {
                    FBLabel(title: "key style", symbol: "circle.grid.3x3.fill")

                    pickerRow("fill", selection: $settings.fillMode, options: PasscodeFillMode.allCases)
                    pickerRow("shape", selection: $settings.shape, options: PasscodeKeyShape.allCases)
                    pickerRow("labels", selection: $settings.labels, options: PasscodeLabelMode.allCases)

                    if settings.fillMode == .single {
                        keySlider("photo zoom", value: $settings.zoom, range: 1.0...2.6)
                        keySlider("left / right", value: $settings.offsetX, range: -0.35...0.35)
                        keySlider("up / down", value: $settings.offsetY, range: -0.35...0.35)
                    } else {
                        Text("cut 3×4 slices the photo into twelve tiles, one per key. zoom and offset are ignored in this mode.")
                            .font(.system(size: 10, weight: .medium, design: .rounded))
                            .foregroundStyle(FBTheme.muted)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .fbCard()

                VStack(alignment: .leading, spacing: 10) {
                    FBLabel(title: "theme name", symbol: "tag.fill")
                    TextField("photo keys", text: $name)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .padding(12)
                        .background(FBTheme.bgLift, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                        .foregroundStyle(FBTheme.cream)
                }
                .fbCard()

                Button {
                    compile(applyNow: false)
                } label: {
                    ButtonLabel(isWorking ? "compiling..." : "save .passthm", symbol: "square.and.arrow.down")
                        .font(.system(size: 15, weight: .black, design: .rounded))
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.plain)
                .padding(.vertical, 14)
                .background(FBTheme.card, in: Capsule())
                .foregroundStyle(FBTheme.cream)
                .overlay {
                    Capsule().strokeBorder(FBTheme.accent.opacity(0.28), lineWidth: 1)
                }
                .disabled(isWorking)

                Button {
                    compile(applyNow: true)
                } label: {
                    ButtonLabel(isWorking ? "compiling..." : "save + apply", symbol: "heart.fill")
                        .font(.system(size: 15, weight: .black, design: .rounded))
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.plain)
                .padding(.vertical, 14)
                .background(FBTheme.gradient, in: Capsule())
                .foregroundStyle(FBTheme.bg)
                .disabled(isWorking)

                Text("writes every key in 4 language slots, white + mask, with blank and lettered lookup names plus the _big marker. the Phone app reads them from TelephonyUI-10 after you apply.")
                    .font(.system(size: 10, weight: .medium, design: .rounded))
                    .foregroundStyle(FBTheme.muted)
                    .multilineTextAlignment(.center)
            }
            .padding(16)
        }
        .background(FBTheme.background)
        .navigationTitle("passcode editor")
        .navigationBarTitleDisplayMode(.inline)
        .onChange(of: pickedItem) { _, newItem in
            guard let newItem else { return }
            Task {
                if let data = try? await newItem.loadTransferable(type: Data.self),
                   let loaded = UIImage(data: data) {
                    let prepared = PassthmEditorView.downscale(loaded)
                    await MainActor.run {
                        image = prepared
                    }
                }
            }
        }
    }

    private var intro: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text("passcode editor")
                .font(.system(size: 26, weight: .black, design: .rounded))
                .foregroundStyle(FBTheme.cream)
            Text("cut a photo into twelve keys, or keep it plain and let the labels do the work. no image is required for the circle look.")
                .font(.system(size: 12, weight: .medium, design: .rounded))
                .foregroundStyle(FBTheme.muted)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func pickerRow<T: Hashable & Identifiable>(
        _ title: String,
        selection: Binding<T>,
        options: [T]
    ) -> some View {
        VStack(spacing: 5) {
            HStack {
                Text(title)
                    .font(.system(size: 11, weight: .semibold, design: .rounded))
                    .foregroundStyle(FBTheme.accentSoft)
                Spacer()
            }
            Picker(title, selection: selection) {
                ForEach(options) { option in
                    Text(optionLabel(option)).tag(option)
                }
            }
            .pickerStyle(.segmented)
            .tint(FBTheme.accent)
        }
    }

    private func optionLabel<T>(_ option: T) -> String {
        if let mode = option as? PasscodeFillMode { return mode.title }
        if let shape = option as? PasscodeKeyShape { return shape.title }
        if let labels = option as? PasscodeLabelMode { return labels.title }
        return String(describing: option)
    }

    private func keySlider(
        _ title: String,
        value: Binding<CGFloat>,
        range: ClosedRange<CGFloat>
    ) -> some View {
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

    private func compile(applyNow: Bool) {
        guard !isWorking else { return }
        if image == nil && settings.fillMode == .slice {
            Alertinator.shared.alert(
                title: "pick a photo first",
                body: "cut 3×4 needs an image. choose a photo, or switch fill to single key and use the plain circle look."
            )
            return
        }

        isWorking = true
        FBHUD.shared.begin("compiling passcode theme", lines: [
            "rendering 12 buttons",
            "white + mask appearance",
            "packing TelephonyUI-10"
        ])

        let source = image
        let settings = settings
        let themeName = name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "photo keys" : name

        DispatchQueue.global(qos: .userInitiated).async {
            do {
                let url = try PassthmBuilder.build(image: source, name: themeName, settings: settings)
                DispatchQueue.main.async {
                    isWorking = false
                    guard let theme = PassthmStore.shared.importTheme(at: url) else {
                        let message = PassthmStore.shared.lastError ?? "the generated theme could not be unpacked."
                        FBHUD.shared.fail(message) {
                            Alertinator.shared.alert(title: "theme build failed", body: message)
                        }
                        return
                    }

                    if applyNow {
                        let ok = PassthmStore.shared.apply(theme)
                        if ok {
                            FBHUD.shared.complete(lines: [
                                "[ok] \(theme.keyCount) key images written",
                                "[ok] phone cache updated"
                            ], acceptLabel: "open phone") {
                                Alertinator.shared.alert(title: "dialer applied", body: KPMsg.applyComp)
                            }
                        } else {
                            let message = PassthmStore.shared.lastError ?? "the theme was saved, but Phone could not be updated."
                            FBHUD.shared.fail(message) {
                                Alertinator.shared.alert(title: "saved, but apply failed", body: message)
                            }
                        }
                    } else {
                        FBHUD.shared.complete(lines: [
                            "[ok] \(theme.keyCount) key images written",
                            "[ok] saved to passcode themes"
                        ], acceptLabel: "nice") {
                            Alertinator.shared.alert(
                                title: "theme saved",
                                body: "\(theme.name) is in the dialer list. tap the heart there to apply it."
                            )
                        }
                    }
                }
            } catch {
                DispatchQueue.main.async {
                    isWorking = false
                    FBHUD.shared.fail(error.localizedDescription) {
                        Alertinator.shared.alert(title: "theme build failed", body: error.localizedDescription)
                    }
                }
            }
        }
    }

    static func downscale(_ image: UIImage) -> UIImage {
        let maxSide: CGFloat = 1400
        let source = image.size
        guard source.width > 0, source.height > 0 else { return image }
        let factor = min(1, maxSide / max(source.width, source.height))
        guard factor < 1 else { return image }

        let size = CGSize(
            width: max(1, floor(source.width * factor)),
            height: max(1, floor(source.height * factor))
        )
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 1
        format.opaque = false
        return UIGraphicsImageRenderer(size: size, format: format).image { _ in
            image.draw(in: CGRect(origin: .zero, size: size))
        }
    }
}

// MARK: - keypad preview

private struct PasscodeKeypadPreview: View {
    var image: UIImage?
    var settings: PasscodeKeySettings

    let rows = [
        ["1", "2", "3"],
        ["4", "5", "6"],
        ["7", "8", "9"],
        ["*", "0", "#"]
    ]

    var body: some View {
        VStack(spacing: 10) {
            ForEach(rows.indices, id: \.self) { rowIndex in
                HStack(spacing: 10) {
                    ForEach(rows[rowIndex].indices, id: \.self) { columnIndex in
                        PasscodeKeyFace(
                            key: rows[rowIndex][columnIndex],
                            index: rowIndex * 3 + columnIndex,
                            image: image,
                            settings: settings
                        )
                    }
                }
            }
        }
        .padding(8)
        .background(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .fill(Color.black.opacity(0.35))
        )
    }
}

private struct PasscodeKeyFace: View {
    var key: String
    var index: Int
    var image: UIImage?
    var settings: PasscodeKeySettings

    private var shape: AnyShape {
        if settings.shape == .circle {
            return AnyShape(Circle())
        }
        return AnyShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
    }

    var body: some View {
        GeometryReader { geo in
            let size = geo.size

            ZStack {
                LinearGradient(
                    colors: [Color(white: 0.17), Color(white: 0.045)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )

                if let image {
                    if settings.fillMode == .slice {
                        Image(uiImage: image)
                            .resizable()
                            .scaledToFill()
                            .frame(width: size.width * 3, height: size.height * 4)
                            .offset(
                                x: -CGFloat(index % 3) * size.width,
                                y: -CGFloat(index / 3) * size.height
                            )
                    } else {
                        Image(uiImage: image)
                            .resizable()
                            .scaledToFill()
                            .frame(
                                width: size.width * max(1, settings.zoom),
                                height: size.height * max(1, settings.zoom)
                            )
                            .offset(
                                x: settings.offsetX * size.width,
                                y: settings.offsetY * size.height
                            )
                    }
                }

                Color.black.opacity(image == nil ? 0.0 : 0.30)

                labels(size: size)
            }
            .frame(width: size.width, height: size.height)
            .clipShape(shape)
            .overlay {
                shape.stroke(FBTheme.accent.opacity(0.35), lineWidth: 1)
            }
        }
        .aspectRatio(1, contentMode: .fit)
    }

    @ViewBuilder
    private func labels(size: CGSize) -> some View {
        if settings.labels != .none {
            VStack(spacing: 0) {
                Text(key == "*" ? "✱" : key)
                    .font(.system(size: size.width * 0.34, weight: .regular))
                    .foregroundStyle(.white.opacity(0.96))
                if settings.labels == .full, let group = letters[key], !group.isEmpty {
                    Text(group)
                        .font(.system(size: size.width * 0.075, weight: .semibold))
                        .tracking(1)
                        .foregroundStyle(.white.opacity(0.78))
                        .padding(.top, size.width * 0.015)
                }
            }
            .offset(y: -size.width * 0.01)
        }
    }

    private var letters: [String: String] {
        [
            "2": "ABC", "3": "DEF", "4": "GHI", "5": "JKL",
            "6": "MNO", "7": "PQRS", "8": "TUV", "9": "WXYZ",
            "0": "+"
        ]
    }
}
