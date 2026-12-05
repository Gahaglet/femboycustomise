//
//  Brand.swift
//  femboycustomise
//
//  Pink, black, hearts, and a suspicious amount of ASCII.
//

import SwiftUI
import UIKit

enum FBTheme {
    static let bg = Color(red: 0.035, green: 0.018, blue: 0.055)
    static let bgLift = Color(red: 0.075, green: 0.035, blue: 0.105)
    static let card = Color(red: 0.105, green: 0.045, blue: 0.135)
    static let pink = Color(red: 1.0, green: 0.373, blue: 0.718)
    static let hotPink = Color(red: 1.0, green: 0.18, blue: 0.60)
    static let softPink = Color(red: 1.0, green: 0.72, blue: 0.87)
    static let lilac = Color(red: 0.72, green: 0.52, blue: 1.0)
    static let cream = Color(red: 1.0, green: 0.95, blue: 0.98)
    static let muted = Color(red: 0.68, green: 0.56, blue: 0.70)

    static var gradient: LinearGradient {
        LinearGradient(
            colors: [hotPink, pink, lilac],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    static var background: some View {
        ZStack {
            bg.ignoresSafeArea()
            RadialGradient(
                colors: [pink.opacity(0.23), .clear],
                center: .topTrailing,
                startRadius: 10,
                endRadius: 480
            )
            .ignoresSafeArea()
            RadialGradient(
                colors: [lilac.opacity(0.15), .clear],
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
                                    colors: [FBTheme.pink.opacity(0.45), FBTheme.lilac.opacity(0.18)],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                ),
                                lineWidth: 1
                            )
                    }
            }
            .shadow(color: FBTheme.hotPink.opacity(0.12), radius: 20, y: 10)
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
        .foregroundStyle(FBTheme.softPink)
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
                .opacity(0.67)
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
                    .foregroundStyle(FBTheme.softPink)
            }
            .padding(20)
        }
        .clipShape(RoundedRectangle(cornerRadius: 30, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 30, style: .continuous)
                .strokeBorder(FBTheme.pink.opacity(0.25), lineWidth: 1)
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
            .shadow(color: FBTheme.pink.opacity(0.7), radius: 10)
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
                colors: [FBTheme.hotPink.opacity(0.35), .clear],
                center: .center,
                startRadius: 20,
                endRadius: 420
            )
            .ignoresSafeArea()

            VStack(spacing: 18) {
                ASCIIArtView()
                    .frame(maxWidth: 330)
                    .shadow(color: FBTheme.pink.opacity(glow ? 0.6 : 0.2), radius: glow ? 30 : 10)
                Text("femboycustomise")
                    .font(.system(size: 28, weight: .black, design: .rounded))
                    .foregroundStyle(FBTheme.cream)
                Text("loading the pink stuff...")
                    .font(.system(size: 12, weight: .semibold, design: .monospaced))
                    .foregroundStyle(FBTheme.softPink)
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
