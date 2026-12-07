//
//  ParticleStudioView.swift
//  femboycustomise
//
//  PNG particles for .tendies. The editor writes a single CAEmitterLayer into
//  the layered template, so PosterBoard keeps the snowfall live.
//

import PhotosUI
import SwiftUI
import UIKit

enum ParticleDirection: String, CaseIterable, Identifiable {
    case top
    case diagonalLeft
    case diagonalRight

    var id: String { rawValue }

    var title: String {
        switch self {
        case .top: return "from top"
        case .diagonalLeft: return "down left"
        case .diagonalRight: return "down right"
        }
    }

    var symbol: String {
        switch self {
        case .top: return "arrow.down"
        case .diagonalLeft: return "arrow.down.left"
        case .diagonalRight: return "arrow.down.right"
        }
    }

    /// CAML documents use a y-up coordinate system. -pi/2 points down.
    var camlLongitude: Double {
        switch self {
        case .top: return -.pi / 2
        case .diagonalLeft: return -.pi * 3 / 4
        case .diagonalRight: return -.pi / 4
        }
    }

    /// UIKit layers are y-down, so the live preview flips the sign.
    var previewLongitude: Double { -camlLongitude }
}

struct ParticleSettings {
    var direction: ParticleDirection = .top
    var speed: Double = 95
    var size: Double = 0.45
    var spreadDegrees: Double = 18
}

struct ParticleStudioView: View {
    @State private var pickedItem: PhotosPickerItem?
    @State private var image: UIImage?
    @State private var name = "particles"
    @State private var settings = ParticleSettings()
    @State private var isSaving = false

    private var previewImage: UIImage { image ?? ParticleSample.image }

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                intro

                ParticlePreview(image: previewImage, settings: settings)
                    .frame(height: 380)
                    .frame(maxWidth: .infinity)
                    .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
                    .overlay {
                        RoundedRectangle(cornerRadius: 26, style: .continuous)
                            .strokeBorder(FBTheme.accent.opacity(0.18), lineWidth: 1)
                    }
                    .overlay(alignment: .topLeading) {
                        Text("live ca preview")
                            .font(.system(size: 9, weight: .bold, design: .monospaced))
                            .foregroundStyle(.white.opacity(0.55))
                            .padding(.horizontal, 9)
                            .padding(.vertical, 6)
                            .background(.black.opacity(0.45), in: Capsule())
                            .padding(12)
                    }

                PhotosPicker(selection: $pickedItem, matching: .images) {
                    HStack(spacing: 8) {
                        Image(systemName: "photo.badge.plus")
                        Text(image == nil ? "pick a png or photo" : "change particle")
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
                    FBLabel(title: "direction", symbol: "arrow.down.forward")

                    HStack(spacing: 9) {
                        ForEach(ParticleDirection.allCases) { direction in
                            Button {
                                settings.direction = direction
                                Haptic.shared.play(.light)
                            } label: {
                                VStack(spacing: 6) {
                                    Image(systemName: direction.symbol)
                                        .font(.system(size: 17, weight: .black))
                                    Text(direction.title)
                                        .font(.system(size: 9, weight: .bold, design: .rounded))
                                }
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 11)
                                .background(
                                    settings.direction == direction ? FBTheme.accent : FBTheme.bgLift,
                                    in: RoundedRectangle(cornerRadius: 14, style: .continuous)
                                )
                                .foregroundStyle(settings.direction == direction ? FBTheme.bg : FBTheme.muted)
                            }
                            .buttonStyle(.plain)
                        }
                    }

                    particleSlider("speed", value: $settings.speed, range: 40...220, suffix: "pt/s")
                    particleSlider("size", value: $settings.size, range: 0.15...1.1, suffix: "x")
                    particleSlider("spread", value: $settings.spreadDegrees, range: 0...120, suffix: "°")

                    Text("spread widens the cone. 0° is a tight stream; 120° is a loose drift. transparent PNGs look best.")
                        .font(.system(size: 10, weight: .medium, design: .rounded))
                        .foregroundStyle(FBTheme.muted)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .fbCard()

                VStack(alignment: .leading, spacing: 10) {
                    FBLabel(title: "name", symbol: "tag.fill")
                    TextField("particle wallpaper", text: $name)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .padding(12)
                        .background(FBTheme.bgLift, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                        .foregroundStyle(FBTheme.cream)
                }
                .fbCard()

                Button {
                    build()
                } label: {
                    ButtonLabel(
                        isSaving ? "building emitter..." : "build particle .tendies",
                        symbol: isSaving ? "showMeProgressPlease" : "sparkles"
                    )
                    .font(.system(size: 15, weight: .black, design: .rounded))
                    .frame(maxWidth: .infinity)
                }
                .buttonStyle(.plain)
                .padding(.vertical, 14)
                .background(FBTheme.gradient, in: Capsule())
                .foregroundStyle(FBTheme.bg)
                .disabled(isSaving)

                Text("the png is capped at 128 px and embedded in Background.ca. the emitter is a real CAEmitterLayer, not a baked animation, so it keeps moving on the lock screen.")
                    .font(.system(size: 10, weight: .medium, design: .rounded))
                    .foregroundStyle(FBTheme.muted)
                    .multilineTextAlignment(.center)
            }
            .padding(16)
        }
        .background(FBTheme.background)
        .navigationTitle("particles")
        .navigationBarTitleDisplayMode(.inline)
        .onChange(of: pickedItem) { _, newItem in
            guard let newItem else { return }
            Task {
                if let data = try? await newItem.loadTransferable(type: Data.self),
                   let loaded = UIImage(data: data) {
                    let prepared = ParticleSample.downscale(loaded)
                    await MainActor.run {
                        image = prepared
                    }
                }
            }
        }
    }

    private var intro: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text("png particles")
                .font(.system(size: 26, weight: .black, design: .rounded))
                .foregroundStyle(FBTheme.cream)
            Text("drop a sprite, pick a direction, and tune the cone. the .tendies keeps the emitter live.")
                .font(.system(size: 12, weight: .medium, design: .rounded))
                .foregroundStyle(FBTheme.muted)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func particleSlider(
        _ title: String,
        value: Binding<Double>,
        range: ClosedRange<Double>,
        suffix: String
    ) -> some View {
        VStack(spacing: 4) {
            HStack {
                Text(title)
                    .font(.system(size: 11, weight: .semibold, design: .rounded))
                    .foregroundStyle(FBTheme.accentSoft)
                Spacer()
                Text(String(format: "%.\(range.upperBound < 2 ? 2 : 0)f %@", value.wrappedValue, suffix))
                    .font(.system(size: 9, weight: .medium, design: .monospaced))
                    .foregroundStyle(FBTheme.muted)
            }
            Slider(value: value, in: range)
                .tint(FBTheme.accent)
        }
    }

    private func build() {
        guard let image else {
            Alertinator.shared.alert(
                title: "pick a particle first",
                body: "choose a png with transparency (a star, a dot, a heart) and the editor will embed it in the emitter."
            )
            return
        }

        isSaving = true
        FBHUD.shared.begin("building particle wallpaper", lines: [
            "opening layered tendies template",
            "embedding 128 px particle asset",
            "writing CAEmitterLayer cell"
        ])

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
            defer { isSaving = false }
            do {
                let safeName = name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "particles" : name
                let url = try TendiesBuilder.buildParticle(image: image, name: safeName, settings: settings)
                guard let object = pbHandler.makeObjectFromTendies(at: url) else {
                    FBHUD.shared.fail("posterboard could not read the generated .tendies.") {
                        Alertinator.shared.alert(
                            title: "posterboard rejected it",
                            body: "the archive was built but PosterBoard could not unpack it. try a smaller or simpler png."
                        )
                    }
                    return
                }
                PosterBoardService.shared.addObject(object)
                Haptic.shared.play(.soft)
                FBHUD.shared.complete(lines: [
                    "[ok] \(object.descrNames.count) descriptor(s) imported",
                    "[ok] \(safeName) is in the wallpapers tab"
                ], acceptLabel: "open wallpapers") {
                    Alertinator.shared.alert(
                        title: "particle wallpaper added",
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

// MARK: - live preview

private struct ParticlePreview: UIViewRepresentable {
    var image: UIImage
    var settings: ParticleSettings

    func makeUIView(context: Context) -> ParticleEmitterView {
        let view = ParticleEmitterView()
        view.update(image: image, settings: settings)
        return view
    }

    func updateUIView(_ uiView: ParticleEmitterView, context: Context) {
        uiView.update(image: image, settings: settings)
    }
}

private final class ParticleEmitterView: UIView {
    private let emitter = CAEmitterLayer()

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .black
        isUserInteractionEnabled = false
        emitter.emitterShape = .rectangle
        emitter.emitterMode = .volume
        emitter.renderMode = .unordered
        emitter.birthRate = 1
        layer.addSublayer(emitter)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        emitter.frame = bounds
        emitter.emitterPosition = CGPoint(x: bounds.midX, y: 0)
        emitter.emitterSize = CGSize(width: max(bounds.width * 1.4, 320), height: 26)
    }

    func update(image: UIImage, settings: ParticleSettings) {
        let cell = CAEmitterCell()
        cell.contents = image.cgImage
        cell.contentsScale = 1
        cell.birthRate = Float(max(4.0, min(30.0, 14.0 * settings.speed / 95.0)))
        cell.lifetime = Float(max(4.0, 980.0 / max(settings.speed, 20)))
        cell.lifetimeRange = cell.lifetime * 0.35
        cell.velocity = CGFloat(settings.speed)
        cell.velocityRange = CGFloat(settings.speed * 0.16)
        cell.emissionLongitude = CGFloat(settings.direction.previewLongitude)
        cell.emissionRange = CGFloat(settings.spreadDegrees * .pi / 180)
        cell.scale = CGFloat(settings.size)
        cell.scaleRange = CGFloat(settings.size * 0.22)
        cell.scaleSpeed = -0.01
        cell.alphaRange = 0.25
        cell.alphaSpeed = -1.0 / cell.lifetime
        cell.spinRange = 0.8
        cell.yAcceleration = CGFloat(settings.speed * 0.10)
        emitter.emitterCells = [cell]
    }
}

// MARK: - sample + asset prep

private enum ParticleSample {
    static let image: UIImage = {
        let size = CGSize(width: 48, height: 48)
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 1
        format.opaque = false
        return UIGraphicsImageRenderer(size: size, format: format).image { context in
            let cg = context.cgContext
            let colors = [UIColor.white.cgColor, UIColor.white.withAlphaComponent(0).cgColor] as CFArray
            let space = CGColorSpaceCreateDeviceRGB()
            guard let gradient = CGGradient(colorsSpace: space, colors: colors, locations: [0, 1]) else { return }
            cg.drawRadialGradient(
                gradient,
                startCenter: CGPoint(x: 24, y: 24),
                startRadius: 0,
                endCenter: CGPoint(x: 24, y: 24),
                endRadius: 22,
                options: []
            )
        }
    }()

    static func downscale(_ image: UIImage) -> UIImage {
        let maxSide: CGFloat = 128
        let source = image.size
        guard source.width > 0, source.height > 0 else { return image }
        let factor = min(1, maxSide / max(source.width, source.height))

        let size = CGSize(
            width: max(1, floor(source.width * factor)),
            height: max(1, floor(source.height * factor))
        )
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 1
        format.opaque = false
        // Redraw even when the sprite is already small: CAEmitterCell reads
        // cgImage directly, so EXIF orientation has to be baked out here.
        return UIGraphicsImageRenderer(size: size, format: format).image { _ in
            image.draw(in: CGRect(origin: .zero, size: size))
        }
    }
}
