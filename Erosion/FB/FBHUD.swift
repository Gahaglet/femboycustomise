//
//  FBHUD.swift
//  femboycustomise
//
//  A full-screen, black-and-white accept screen for anything that writes to
//  the system. Deliberately terminal-shaped: ASCII mascot, monospace log, and
//  one big ACCEPT target when the work is done.
//

import Combine
import SwiftUI
import UIKit

@MainActor
final class FBHUD: ObservableObject {
    static let shared = FBHUD()

    @Published private(set) var visible = false
    @Published private(set) var title = ""
    @Published private(set) var lines: [String] = []
    @Published private(set) var isComplete = false
    @Published private(set) var acceptLabel = "accept"

    private var acceptAction: (() -> Void)?

    private init() {}

    func begin(_ title: String, lines: [String] = []) {
        self.title = title
        self.lines = lines
        isComplete = false
        acceptLabel = "accept"
        acceptAction = nil
        withAnimation(.easeOut(duration: 0.18)) {
            visible = true
        }
        Haptic.shared.play(.light)
    }

    func note(_ line: String) {
        guard visible else { return }
        lines.append(line)
    }

    func complete(
        lines extraLines: [String] = [],
        acceptLabel: String = "accept",
        onAccept: (() -> Void)? = nil
    ) {
        guard visible else {
            onAccept?()
            return
        }
        lines.append(contentsOf: extraLines)
        self.acceptLabel = acceptLabel
        acceptAction = onAccept
        isComplete = true
        Haptic.shared.play(.soft)
    }

    func fail(_ message: String, onAccept: (() -> Void)? = nil) {
        complete(lines: ["[!!] \(message)"], acceptLabel: "dismiss", onAccept: onAccept)
    }

    func accept() {
        let action = acceptAction
        acceptAction = nil
        withAnimation(.easeIn(duration: 0.22)) {
            visible = false
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.24) {
            action?()
        }
    }
}

struct FBHUDOverlay: View {
    @ObservedObject private var hud = FBHUD.shared
    @State private var scanning = false
    @State private var cursorOn = true

    var body: some View {
        if hud.visible {
            ZStack {
                Color.black.ignoresSafeArea()

                scanlines
                    .opacity(0.16)
                    .ignoresSafeArea()

                VStack(spacing: 0) {
                    topBar
                    Spacer(minLength: 12)

                    ASCIIArtView()
                        .frame(maxWidth: 350)
                        .padding(.horizontal, 24)
                        .shadow(color: .white.opacity(scanning ? 0.26 : 0.10), radius: 26)
                        .scaleEffect(scanning ? 1.008 : 1.0)

                    Text(hud.title.uppercased())
                        .font(.system(size: 15, weight: .black, design: .monospaced))
                        .tracking(3)
                        .foregroundStyle(.white)
                        .padding(.top, 18)
                        .multilineTextAlignment(.center)

                    log
                        .padding(.top, 12)

                    Spacer(minLength: 14)

                    if hud.isComplete {
                        acceptButton
                    } else {
                        workingBar
                    }
                }
                .padding(.horizontal, 24)
                .padding(.top, 12)
                .padding(.bottom, 24)

                Rectangle()
                    .fill(
                        LinearGradient(
                            colors: [.clear, .white.opacity(0.055), .clear],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .frame(height: 120)
                    .offset(y: scanning ? 420 : -430)
                    .blendMode(.plusLighter)
                    .allowsHitTesting(false)
            }
            .transition(.opacity)
            .zIndex(100)
            .onAppear {
                withAnimation(.linear(duration: 2.4).repeatForever(autoreverses: false)) {
                    scanning = true
                }
                withAnimation(.easeInOut(duration: 0.55).repeatForever(autoreverses: true)) {
                    cursorOn = false
                }
            }
        }
    }

    private var topBar: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 3) {
                Text("femboycustomise")
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .foregroundStyle(.white)
                Text("worse_query / on-device")
                    .font(.system(size: 9, weight: .medium, design: .monospaced))
                    .foregroundStyle(.white.opacity(0.45))
            }
            Spacer()
            Text(hud.isComplete ? "[ ok ]" : "[ busy ]")
                .font(.system(size: 10, weight: .bold, design: .monospaced))
                .foregroundStyle(hud.isComplete ? .white : .white.opacity(0.55))
                .padding(.horizontal, 9)
                .padding(.vertical, 5)
                .overlay {
                    RoundedRectangle(cornerRadius: 4)
                        .strokeBorder(.white.opacity(0.25), lineWidth: 1)
                }
        }
    }

    private var log: some View {
        let recent = Array(hud.lines.suffix(6))
        return VStack(alignment: .leading, spacing: 5) {
            ForEach(recent.indices, id: \.self) { index in
                HStack(alignment: .top, spacing: 7) {
                    Text(index == recent.count - 1 ? ">" : " ")
                        .foregroundStyle(.white.opacity(0.5))
                    Text(recent[index])
                        .foregroundStyle(recent[index].hasPrefix("[!!]") ? Color(red: 1, green: 0.55, blue: 0.55) : .white.opacity(0.78))
                }
                .font(.system(size: 10, weight: .medium, design: .monospaced))
            }

            HStack(spacing: 6) {
                Text(">")
                    .foregroundStyle(.white.opacity(0.5))
                Rectangle()
                    .fill(.white)
                    .frame(width: 7, height: 11)
                    .opacity(cursorOn ? 1 : 0)
            }
            .font(.system(size: 10, weight: .medium, design: .monospaced))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .animation(.easeOut(duration: 0.18), value: hud.lines)
    }

    private var workingBar: some View {
        VStack(spacing: 8) {
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Rectangle()
                        .fill(.white.opacity(0.12))
                        .frame(height: 2)
                    Rectangle()
                        .fill(.white)
                        .frame(width: geo.size.width * 0.28, height: 2)
                        .offset(x: scanning ? geo.size.width * 0.72 : 0)
                }
            }
            .frame(height: 2)

            Text("do not close the app")
                .font(.system(size: 9, weight: .medium, design: .monospaced))
                .tracking(1.2)
                .foregroundStyle(.white.opacity(0.4))
        }
    }

    private var acceptButton: some View {
        Button {
            hud.accept()
        } label: {
            HStack(spacing: 10) {
                Text("[")
                Text(hud.acceptLabel.uppercased())
                    .tracking(2.6)
                Text("]")
            }
            .font(.system(size: 17, weight: .black, design: .monospaced))
            .foregroundStyle(.black)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 16)
            .background(.white)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(hud.acceptLabel)
    }

    private var scanlines: some View {
        GeometryReader { geo in
            Path { path in
                var y: CGFloat = 0
                while y < geo.size.height {
                    path.move(to: CGPoint(x: 0, y: y))
                    path.addLine(to: CGPoint(x: geo.size.width, y: y))
                    y += 4
                }
            }
            .stroke(Color.white.opacity(0.16), lineWidth: 0.5)
        }
    }
}
