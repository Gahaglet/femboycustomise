//
//  Brand.swift
//  femboycustomise
//
//  Near-black, silver, ASCII, and a suspicious amount of terminal.
//

import SwiftUI
import UIKit

enum FBTheme {
    // Neutral, slightly cool near-black. Nothing here is pure black, so cards
    // and sheets still have an edge on OLED panels.
    static let bg = Color(red: 0.031, green: 0.033, blue: 0.038)
    static let bgLift = Color(red: 0.062, green: 0.065, blue: 0.073)
    static let card = Color(red: 0.094, green: 0.098, blue: 0.109)

    // Silver accent scale. Every screen pulls from one monochrome palette.
    static let accent = Color(red: 0.84, green: 0.86, blue: 0.90)
    static let accentStrong = Color(red: 0.97, green: 0.975, blue: 0.985)
    static let accentSoft = Color(red: 0.70, green: 0.72, blue: 0.77)
    static let steel = Color(red: 0.46, green: 0.485, blue: 0.54)
    static let cream = Color(red: 0.95, green: 0.95, blue: 0.96)
    static let muted = Color(red: 0.52, green: 0.535, blue: 0.58)

    static var gradient: LinearGradient {
        LinearGradient(
            colors: [accentStrong, accent, steel],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    static var background: some View {
        ZStack {
            bg.ignoresSafeArea()
            RadialGradient(
                colors: [accent.opacity(0.075), .clear],
                center: .topTrailing,
                startRadius: 10,
                endRadius: 480
            )
            .ignoresSafeArea()
            RadialGradient(
                colors: [steel.opacity(0.09), .clear],
                center: .bottomLeading,
                startRadius: 10,
                endRadius: 420
            )
            .ignoresSafeArea()
        }
    }
}

extension Color {
    init(hex: UInt32, alpha: Double = 1.0) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xff) / 255.0,
            green: Double((hex >> 8) & 0xff) / 255.0,
            blue: Double(hex & 0xff) / 255.0,
            opacity: alpha
        )
    }

    var uiColor: UIColor { UIColor(self) }
}

struct FBGlassCard: ViewModifier {
    var padding: CGFloat = 16
    var radius: CGFloat = 24

    func body(content: Content) -> some View {
        content
            .padding(padding)
            .background {
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .fill(FBTheme.card.opacity(0.82))
                    .overlay {
                        RoundedRectangle(cornerRadius: radius, style: .continuous)
                            .strokeBorder(
                                LinearGradient(
                                    colors: [FBTheme.accent.opacity(0.20), FBTheme.accent.opacity(0.05)],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                ),
                                lineWidth: 1
                            )
                    }
            }
            .shadow(color: Color.black.opacity(0.38), radius: 20, y: 10)
    }
}

extension View {
    func fbCard(padding: CGFloat = 16, radius: CGFloat = 24) -> some View {
        modifier(FBGlassCard(padding: padding, radius: radius))
    }
}

struct FBLabel: View {
    var title: String
    var symbol: String

    var body: some View {
        HStack(spacing: 7) {
            Image(systemName: symbol)
                .font(.caption.weight(.bold))
            Text(title.uppercased())
                .font(.caption.weight(.heavy))
                .tracking(1.4)
        }
        .foregroundStyle(FBTheme.accentSoft)
    }
}

struct FBHero: View {
    var title: String
    var subtitle: String
    var height: CGFloat = 250

    var body: some View {
        ZStack(alignment: .bottomLeading) {
            Image("ASCIIGlow")
                .resizable()
                .scaledToFill()
                .frame(maxWidth: .infinity)
                .frame(height: height)
                .clipped()
                .opacity(0.58)
                .overlay {
                    LinearGradient(
                        colors: [.clear, FBTheme.bg.opacity(0.35), FBTheme.bg],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                }

            VStack(alignment: .leading, spacing: 6) {
                Text(title)
                    .font(.system(size: 33, weight: .black, design: .rounded))
                    .foregroundStyle(FBTheme.cream)
                Text(subtitle)
                    .font(.system(size: 14, weight: .medium, design: .rounded))
                    .foregroundStyle(FBTheme.accentSoft)
            }
            .padding(20)
        }
        .clipShape(RoundedRectangle(cornerRadius: 30, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 30, style: .continuous)
                .strokeBorder(FBTheme.accent.opacity(0.14), lineWidth: 1)
        }
    }
}

struct ASCIIArtView: View {
    var body: some View {
        Image("ASCIIGlow")
            .resizable()
            .scaledToFit()
            .accessibilityLabel("femboycustomise ASCII mascot")
    }
}

struct FBHeart: View {
    @State private var beat = false

    var body: some View {
        Image(systemName: "heart.fill")
            .foregroundStyle(FBTheme.gradient)
            .scaleEffect(beat ? 1.12 : 1.0)
            .shadow(color: FBTheme.accent.opacity(0.35), radius: 10)
            .onAppear {
                withAnimation(.easeInOut(duration: 0.9).repeatForever(autoreverses: true)) {
                    beat = true
                }
            }
    }
}

struct FBSplashView: View {
    @State private var glow = false

    var body: some View {
        ZStack {
            FBTheme.bg.ignoresSafeArea()
            RadialGradient(
                colors: [FBTheme.accent.opacity(0.10), .clear],
                center: .center,
                startRadius: 20,
                endRadius: 420
            )
            .ignoresSafeArea()

            VStack(spacing: 18) {
                ASCIIArtView()
                    .frame(maxWidth: 330)
                    .shadow(color: FBTheme.accent.opacity(glow ? 0.35 : 0.10), radius: glow ? 30 : 10)
                Text("femboycustomise")
                    .font(.system(size: 28, weight: .black, design: .rounded))
                    .foregroundStyle(FBTheme.cream)
                Text("loading the sandbox...")
                    .font(.system(size: 12, weight: .semibold, design: .monospaced))
                    .foregroundStyle(FBTheme.accentSoft)
            }
            .padding(28)
        }
        .onAppear {
            withAnimation(.easeInOut(duration: 1.2).repeatForever(autoreverses: true)) {
                glow = true
            }
        }
    }
}
