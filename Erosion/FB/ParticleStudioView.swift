//
//  ParticleStudioView.swift
//  femboycustomise
//
//  PNG particles for .tendies. The editor writes one animated CALayer per
//  particle into the FLOATING layer, matching the Tendies Maker mechanics:
//  y/x keyframes, sway, rotation and a fade at both ends of the loop.
//

import PhotosUI
import SwiftUI
import UIKit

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

                ZStack {
                    Color.black
                    ParticleLayerPreview(image: previewImage, settings: settings)
                }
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

                    ParticleDirectionPicker(direction: $settings.direction)

                    ParticleSliderRow(title: "speed", value: $settings.speed, range: 40...220, suffix: "pt/s")
                    ParticleSliderRow(title: "size", value: $settings.size, range: 0.15...1.1, suffix: "x", decimals: 2)
                    ParticleSliderRow(title: "spread", value: $settings.spreadDegrees, range: 0...120, suffix: "°")
                    ParticleSliderRow(title: "count", value: $settings.count, range: 8...80, suffix: "")

                    Text("spread widens the cone. 0° is a tight stream; 120° is a loose drift. count is how many sprites share the screen. transparent PNGs look best.")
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
                        isSaving ? "building particles..." : "build particle .tendies",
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

                Text("the png is capped at 128 px. the build writes one animated CALayer per particle into the FLOATING layer with keyframe paths, so the lock screen keeps moving without an emitter.")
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
                    let prepared = ParticlePlanner.prepare(loaded)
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
            Text("drop a sprite, pick a direction, and tune the cone. the .tendies keeps the particle layers live.")
                .font(.system(size: 12, weight: .medium, design: .rounded))
                .foregroundStyle(FBTheme.muted)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func build() {
        guard let image else {
            Alertinator.shared.alert(
                title: "pick a particle first",
                body: "choose a png with transparency (a star, a dot, a heart) and the editor will embed it in the moving wallpaper."
            )
            return
        }

        isSaving = true
        FBHUD.shared.begin("building particle wallpaper", lines: [
            "opening parameterized tendies template",
            "embedding 128 px particle asset",
            "plotting \(Int(settings.count.rounded())) animated layers"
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

// MARK: - reusable controls

struct ParticleDirectionPicker: View {
    @Binding var direction: ParticleDirection

    var body: some View {
        HStack(spacing: 9) {
            ForEach(ParticleDirection.allCases) { option in
                Button {
                    direction = option
                    Haptic.shared.play(.light)
                } label: {
                    VStack(spacing: 6) {
                        Image(systemName: option.symbol)
                            .font(.system(size: 17, weight: .black))
                        Text(option.title)
                            .font(.system(size: 9, weight: .bold, design: .rounded))
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 11)
                    .background(
                        direction == option ? FBTheme.accent : FBTheme.bgLift,
                        in: RoundedRectangle(cornerRadius: 14, style: .continuous)
                    )
                    .foregroundStyle(direction == option ? FBTheme.bg : FBTheme.muted)
                }
                .buttonStyle(.plain)
            }
        }
    }
}

struct ParticleSliderRow: View {
    var title: String
    @Binding var value: Double
    var range: ClosedRange<Double>
    var suffix: String = ""
    var decimals: Int = 0

    var body: some View {
        VStack(spacing: 4) {
            HStack {
                Text(title)
                    .font(.system(size: 11, weight: .semibold, design: .rounded))
                    .foregroundStyle(FBTheme.accentSoft)
                Spacer()
                Text(valueText)
                    .font(.system(size: 9, weight: .medium, design: .monospaced))
                    .foregroundStyle(FBTheme.muted)
            }
            Slider(value: $value, in: range)
                .tint(FBTheme.accent)
        }
    }

    private var valueText: String {
        let number = String(format: "%.\(decimals)f", value)
        return suffix.isEmpty ? number : "\(number) \(suffix)"
    }
}

// MARK: - live preview

struct ParticleLayerPreview: UIViewRepresentable {
    var image: UIImage
    var settings: ParticleSettings

    func makeUIView(context: Context) -> ParticlePreviewView {
        let view = ParticlePreviewView()
        view.update(image: image, settings: settings)
        return view
    }

    func updateUIView(_ uiView: ParticlePreviewView, context: Context) {
        uiView.update(image: image, settings: settings)
    }
}

final class ParticlePreviewView: UIView {
    private var sprite: UIImage?
    private var settings = ParticleSettings()
    private var lastSignature = ""

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
        isOpaque = false
        isUserInteractionEnabled = false
        clipsToBounds = true
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func update(image: UIImage, settings: ParticleSettings) {
        sprite = image
        self.settings = settings
        rebuildIfNeeded()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        rebuildIfNeeded()
    }

    private func rebuildIfNeeded() {
        guard bounds.width > 1, bounds.height > 1, let sprite else { return }

        let signature = [
            "\(ObjectIdentifier(sprite))",
            "\(Int(bounds.width.rounded()))x\(Int(bounds.height.rounded()))",
            settings.direction.rawValue,
            "\(settings.speed)",
            "\(settings.size)",
            "\(settings.spreadDegrees)",
            "\(settings.count)"
        ].joined(separator: "|")
        guard signature != lastSignature else { return }
        lastSignature = signature

        layer.sublayers?.forEach { $0.removeFromSuperlayer() }

        let prepared = ParticlePlanner.prepare(sprite)
        guard let contents = prepared.cgImage else { return }
        let plans = ParticlePlanner.plans(
            sprite: prepared,
            settings: settings,
            canvas: bounds.size
        )

        for (index, plan) in plans.enumerated() {
            let particle = CALayer()
            particle.name = "particle \(index)"
            particle.contents = contents
            particle.contentsScale = 1
            particle.contentsGravity = .resize
            particle.bounds = CGRect(origin: .zero, size: plan.size)
            particle.position = plan.start
            particle.opacity = Float(plan.opacity)
            addAnimations(to: particle, plan: plan)
            layer.addSublayer(particle)
        }
    }

    private func addAnimations(to particle: CALayer, plan: ParticlePlan) {
        let fall = CAKeyframeAnimation(keyPath: "position.y")
        fall.values = [
            NSNumber(value: Double(plan.start.y)),
            NSNumber(value: Double(plan.end.y))
        ]
        configure(fall, plan: plan)
        particle.add(fall, forKey: "fall")

        let dx = plan.end.x - plan.start.x
        if abs(dx) > 0.5 || plan.sway > 0 {
            let drift = CAKeyframeAnimation(keyPath: "position.x")
            if plan.sway > 0 {
                drift.values = [
                    NSNumber(value: Double(plan.start.x)),
                    NSNumber(value: Double(plan.start.x + dx * 0.33 + plan.sway)),
                    NSNumber(value: Double(plan.start.x + dx * 0.66 - plan.sway)),
                    NSNumber(value: Double(plan.end.x))
                ]
                drift.keyTimes = [0, 0.33, 0.66, 1]
            } else {
                drift.values = [
                    NSNumber(value: Double(plan.start.x)),
                    NSNumber(value: Double(plan.end.x))
                ]
            }
            configure(drift, plan: plan)
            particle.add(drift, forKey: "drift")
        }

        if abs(plan.spin) > 0.01 {
            let turn = CAKeyframeAnimation(keyPath: "transform.rotation.z")
            turn.values = [NSNumber(value: 0), NSNumber(value: plan.spin)]
            configure(turn, plan: plan)
            particle.add(turn, forKey: "turn")
        }

        let fade = CAKeyframeAnimation(keyPath: "opacity")
        fade.values = [
            NSNumber(value: 0),
            NSNumber(value: plan.opacity),
            NSNumber(value: plan.opacity),
            NSNumber(value: 0)
        ]
        fade.keyTimes = [0, 0.07, 0.93, 1]
        configure(fade, plan: plan)
        particle.add(fade, forKey: "fade")
    }

    private func configure(_ animation: CAKeyframeAnimation, plan: ParticlePlan) {
        animation.duration = plan.duration
        animation.timeOffset = plan.delay
        animation.repeatCount = .infinity
        animation.timingFunction = CAMediaTimingFunction(name: .linear)
        animation.isRemovedOnCompletion = false
        animation.fillMode = .both
    }
}

// MARK: - sample sprite

enum ParticleSample {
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
}
