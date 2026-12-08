//
//  ParticleEngine.swift
//  femboycustomise
//
//  Shared particle planner for the photo editor and the particle editor.
//  Tendies Maker writes particles as individual CAKeyframeAnimation layers in
//  the Floating view; PosterBoard keeps those animations live. This file builds
//  the same plan once, then both the on-screen preview and the .tendies writer
//  consume it.
//

import UIKit

enum ParticleDirection: String, CaseIterable, Identifiable, Codable, Hashable {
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

    /// Tilt from straight down, in UIKit screen coordinates (y grows down).
    var tilt: Double {
        switch self {
        case .top: return 0
        case .diagonalLeft: return -.pi / 4
        case .diagonalRight: return .pi / 4
        }
    }
}

struct ParticleSettings: Codable, Hashable {
    var direction: ParticleDirection = .top
    var speed: Double = 95
    var size: Double = 0.45
    var spreadDegrees: Double = 18
    var count: Double = 32
}

/// One sprite's trip across the screen. Coordinates are UIKit-style (y down).
/// The Floating CAML root is unflipped, so the writer keeps these values as is.
struct ParticlePlan {
    var size: CGSize
    var start: CGPoint
    var end: CGPoint
    var sway: CGFloat
    var duration: Double
    var delay: Double
    var spin: Double
    var opacity: Double
}

enum ParticlePlanner {
    static let screen = CGSize(width: 390, height: 844)

    /// Cap the sprite at 128 px and redraw it so EXIF rotation is baked out.
    /// CAEmitterCell and CALayer.contents both read cgImage directly.
    static func prepare(_ image: UIImage) -> UIImage {
        let maxSide: CGFloat = 128
        let source = image.size.width > 0 && image.size.height > 0
            ? image.size
            : CGSize(width: 48, height: 48)
        let factor = min(1, maxSide / max(source.width, source.height))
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

    static func plans(
        sprite: UIImage,
        settings: ParticleSettings,
        canvas: CGSize = screen
    ) -> [ParticlePlan] {
        guard canvas.width > 1, canvas.height > 1 else { return [] }
        guard sprite.size.width > 0, sprite.size.height > 0 else { return [] }

        let width = max(2, sprite.size.width * CGFloat(settings.size))
        let height = max(2, sprite.size.height * CGFloat(settings.size))
        let margin = height + 18
        let travel = canvas.height + margin * 2
        let speed = max(20, settings.speed)
        let count = max(1, min(120, Int(settings.count.rounded())))
        let spread = min(80, max(0, settings.spreadDegrees)) * .pi / 180

        var rng = ParticleRNG(seed: 0x4642_5041_5254_31) // "FBPART1"

        return (0..<count).map { index in
            // Spread lanes evenly so the screen never looks clumped, then jitter
            // each particle inside its lane.
            let lane = (Double(index) + 0.5) / Double(count) * Double(canvas.width)
            let jitter = rng.double(-0.35...0.35) * Double(canvas.width) / Double(count)
            let centerX = lane + jitter

            // A wider spread opens the cone around the chosen direction, the
            // same way CAEmitterCell.emissionRange widens an emitter cone.
            let angle = settings.direction.tilt + rng.double(-spread...spread)
            let drift = tan(angle) * Double(travel)

            let duration = max(
                1.2,
                Double(travel) / speed * rng.double(0.82...1.18)
            )
            let delay = rng.double(0...duration)
            let sway = rng.chance(0.55) ? CGFloat(rng.double(3...20)) : 0
            let spin = rng.chance(0.45) ? rng.double(-1.2...1.2) * 2 * .pi : 0
            let opacity = rng.double(0.65...1.0)

            return ParticlePlan(
                size: CGSize(width: width, height: height),
                start: CGPoint(x: CGFloat(centerX - drift / 2), y: -margin),
                end: CGPoint(x: CGFloat(centerX + drift / 2), y: canvas.height + margin),
                sway: sway,
                duration: duration,
                delay: delay,
                spin: spin,
                opacity: opacity
            )
        }
    }
}

// MARK: - deterministic random

private struct ParticleRNG {
    private var state: UInt64

    init(seed: UInt64) {
        state = seed == 0 ? 0x9E37_79B9_7F4A_7C15 : seed
    }

    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }

    mutating func double(_ range: ClosedRange<Double>) -> Double {
        let unit = Double(next() >> 11) * (1.0 / 9_007_199_254_740_992.0)
        return range.lowerBound + unit * (range.upperBound - range.lowerBound)
    }

    mutating func chance(_ probability: Double) -> Bool {
        double(0...1) < probability
    }
}
