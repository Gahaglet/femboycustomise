//
//  DeviceSupport.swift
//  femboycustomise
//
//  What the device is, what iOS it runs, and which toys actually work.
//

import Foundation
import SwiftUI
import UIKit

struct FBDeviceModel: Identifiable, Hashable {
    var id: String { identifiers.first ?? name }
    var name: String
    var identifiers: [String]
    var year: String
    var note: String

    var label: String { "\(name) · \(year)" }
}

enum FBDevices {
    static let all: [FBDeviceModel] = [
        .init(name: "iPhone 11", identifiers: ["iPhone12,1"], year: "2019", note: "A13 · iOS 26 supported"),
        .init(name: "iPhone 11 Pro", identifiers: ["iPhone12,3"], year: "2019", note: "A13 · iOS 26 supported"),
        .init(name: "iPhone 11 Pro Max", identifiers: ["iPhone12,5"], year: "2019", note: "A13 · iOS 26 supported"),
        .init(name: "iPhone SE (2nd gen)", identifiers: ["iPhone12,8"], year: "2020", note: "A13 · iOS 26 supported"),
        .init(name: "iPhone 12 mini", identifiers: ["iPhone13,1"], year: "2020", note: "A14 · iOS 26 supported"),
        .init(name: "iPhone 12", identifiers: ["iPhone13,2"], year: "2020", note: "A14 · iOS 26 supported"),
        .init(name: "iPhone 12 Pro", identifiers: ["iPhone13,3"], year: "2020", note: "A14 · iOS 26 supported"),
        .init(name: "iPhone 12 Pro Max", identifiers: ["iPhone13,4"], year: "2020", note: "A14 · iOS 26 supported"),
        .init(name: "iPhone 13 mini", identifiers: ["iPhone14,4"], year: "2021", note: "A15 · iOS 26 supported"),
        .init(name: "iPhone 13", identifiers: ["iPhone14,5"], year: "2021", note: "A15 · iOS 26 supported"),
        .init(name: "iPhone 13 Pro", identifiers: ["iPhone14,2"], year: "2021", note: "A15 · iOS 26 supported"),
        .init(name: "iPhone 13 Pro Max", identifiers: ["iPhone14,3"], year: "2021", note: "A15 · iOS 26 supported"),
        .init(name: "iPhone SE (3rd gen)", identifiers: ["iPhone14,6"], year: "2022", note: "A15 · iOS 26 supported"),
        .init(name: "iPhone 14", identifiers: ["iPhone14,7"], year: "2022", note: "A15 · iOS 26 supported"),
        .init(name: "iPhone 14 Plus", identifiers: ["iPhone14,8"], year: "2022", note: "A15 · iOS 26 supported"),
        .init(name: "iPhone 14 Pro", identifiers: ["iPhone15,2"], year: "2022", note: "A16 · iOS 26 supported"),
        .init(name: "iPhone 14 Pro Max", identifiers: ["iPhone15,3"], year: "2022", note: "A16 · iOS 26 supported"),
        .init(name: "iPhone 15", identifiers: ["iPhone15,4"], year: "2023", note: "A16 · iOS 26 supported"),
        .init(name: "iPhone 15 Plus", identifiers: ["iPhone15,5"], year: "2023", note: "A16 · iOS 26 supported"),
        .init(name: "iPhone 15 Pro", identifiers: ["iPhone16,1"], year: "2023", note: "A17 Pro · iOS 26 supported"),
        .init(name: "iPhone 15 Pro Max", identifiers: ["iPhone16,2"], year: "2023", note: "A17 Pro · iOS 26 supported"),
        .init(name: "iPhone 16e", identifiers: ["iPhone17,5"], year: "2025", note: "A18 · iOS 26 supported"),
        .init(name: "iPhone 16", identifiers: ["iPhone17,3"], year: "2024", note: "A18 · iOS 26 supported"),
        .init(name: "iPhone 16 Plus", identifiers: ["iPhone17,4"], year: "2024", note: "A18 · iOS 26 supported"),
        .init(name: "iPhone 16 Pro", identifiers: ["iPhone17,1"], year: "2024", note: "A18 Pro · iOS 26 supported"),
        .init(name: "iPhone 16 Pro Max", identifiers: ["iPhone17,2"], year: "2024", note: "A18 Pro · iOS 26 supported"),
        .init(name: "iPhone Air", identifiers: ["iPhone18,4"], year: "2025", note: "A19 Pro · iOS 26 supported"),
        .init(name: "iPhone 17", identifiers: ["iPhone18,3"], year: "2025", note: "A19 · iOS 26 supported"),
        .init(name: "iPhone 17 Pro", identifiers: ["iPhone18,1"], year: "2025", note: "A19 Pro · iOS 26 supported"),
        .init(name: "iPhone 17 Pro Max", identifiers: ["iPhone18,2"], year: "2025", note: "A19 Pro · iOS 26 supported"),
        .init(name: "iPhone 17e", identifiers: ["iPhone18,5"], year: "2026", note: "A19 · iOS 26 supported"),
        .init(name: "iPhone 18 Pro", identifiers: ["iPhone19,1"], year: "2026", note: "A20 Pro · ships with iOS 27"),
        .init(name: "iPhone 18 Pro Max", identifiers: ["iPhone19,2"], year: "2026", note: "A20 Pro · ships with iOS 27"),
        .init(name: "iPhone Duo", identifiers: ["iPhone19,3"], year: "2026", note: "A20 · ships with iOS 27"),
        .init(name: "iPhone 18", identifiers: ["iPhone20,1"], year: "2027 (expected)", note: "not released yet"),
        .init(name: "iPhone 18e", identifiers: ["iPhone20,2"], year: "2027 (expected)", note: "not released yet")
    ]

    static func model(for machine: String) -> FBDeviceModel? {
        all.first { $0.identifiers.contains(machine) }
    }
}

struct FBDeviceStatus {
    var machine: String
    var model: FBDeviceModel?
    var systemVersion: String
    var build: String
    var isSupportedOS: Bool

    var displayName: String {
        model?.name ?? "Unknown iPhone (\(machine))"
    }

    var compatibilityTitle: String {
        if isSupportedOS { return "worse_query ready" }
        if systemVersion.hasPrefix("27.") { return "probably too new" }
        return "not supported here"
    }

    var compatibilityDetail: String {
        if isSupportedOS {
            return "iOS 26.0–26.6.2 supports .tendies and dialer themes. Gestalt tweaks stay off on iOS 26."
        }
        if systemVersion.hasPrefix("27.") {
            return "iOS 27.0–27.2.1 works. iOS 27.3 beta 2 and later patched worse_query."
        }
        return "This build only targets iOS 26.x. Do not update if you want to keep using worse_query."
    }

    static var current: FBDeviceStatus {
        let version = UIDevice.current.systemVersion
        let parts = version.split(separator: ".").compactMap { Int($0) }
        let major = parts.indices.contains(0) ? parts[0] : 0
        let minor = parts.indices.contains(1) ? parts[1] : 0
        let patch = parts.indices.contains(2) ? parts[2] : 0

        let supported: Bool
        switch major {
        case 26:
            supported = minor < 6 || (minor == 6 && patch <= 2)
        case 27:
            supported = minor < 2 || (minor == 2 && patch <= 1)
        default:
            supported = false
        }

        return FBDeviceStatus(
            machine: machineName(),
            model: FBDevices.model(for: machineName()),
            systemVersion: version,
            build: buildNumber(),
            isSupportedOS: supported
        )
    }
}

struct DeviceCheckView: View {
    private let status = FBDeviceStatus.current
    @State private var selected: String = FBDeviceStatus.current.machine

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                FBHero(
                    title: "your phone",
                    subtitle: "one device, one exploit, zero PC after setup",
                    height: 165
                )

                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(status.displayName)
                                .font(.system(size: 24, weight: .black, design: .rounded))
                                .foregroundStyle(FBTheme.cream)
                            Text("iOS \(status.systemVersion) (\(status.build))")
                                .font(.system(size: 12, weight: .semibold, design: .monospaced))
                                .foregroundStyle(FBTheme.accentSoft)
                        }
                        Spacer()
                        Text(status.compatibilityTitle)
                            .font(.system(size: 10, weight: .black, design: .rounded))
                            .padding(.horizontal, 10)
                            .padding(.vertical, 7)
                            .background(status.isSupportedOS ? Color.green.opacity(0.18) : Color.orange.opacity(0.18), in: Capsule())
                            .foregroundStyle(status.isSupportedOS ? Color.green : Color.orange)
                    }

                    Text(status.compatibilityDetail)
                        .font(.system(size: 13, weight: .medium, design: .rounded))
                        .foregroundStyle(FBTheme.muted)
                        .fixedSize(horizontal: false, vertical: true)

                    Text("machine: \(status.machine)")
                        .font(.system(size: 11, weight: .medium, design: .monospaced))
                        .foregroundStyle(FBTheme.muted.opacity(0.8))
                }
                .fbCard()

                VStack(alignment: .leading, spacing: 10) {
                    FBLabel(title: "what works on 26.3.1", symbol: "checkmark.seal.fill")
                    featureRow("tendies wallpapers", detail: "PosterBoard import + apply", on: status.isSupportedOS)
                    featureRow("passthm dialer themes", detail: "TelephonyUI-10 cache swap", on: status.isSupportedOS)
                    featureRow("ca projects", detail: "import, wrap, apply as tendies", on: status.isSupportedOS)
                    featureRow("in-app editor", detail: "offline, local, no exploit needed", on: true)
                    featureRow("MobileGestalt tweaks", detail: "not available on iOS 26", on: false)
                }
                .fbCard()

                VStack(alignment: .leading, spacing: 10) {
                    FBLabel(title: "device picker", symbol: "iphone.gen3")
                    Picker("Device", selection: $selected) {
                        ForEach(FBDevices.all) { device in
                            Text(device.name).tag(device.identifiers.first ?? device.name)
                        }
                    }
                    .pickerStyle(.menu)
                    .tint(FBTheme.accent)

                    if let device = FBDevices.all.first(where: { $0.identifiers.contains(selected) }) {
                        HStack {
                            Text(device.label)
                            Spacer()
                            Text(device.note)
                                .foregroundStyle(FBTheme.accentSoft)
                        }
                        .font(.system(size: 12, weight: .semibold, design: .rounded))
                    }

                    Text("18 Pro / Pro Max / Duo are real and already announced, but they ship with iOS 27. The base iPhone 18 and 18e are expected in spring 2027. iOS 26.3.1 only matters for iPhone 11 through 17e.")
                        .font(.system(size: 12, weight: .medium, design: .rounded))
                        .foregroundStyle(FBTheme.muted)
                }
                .fbCard()
            }
            .padding(16)
        }
        .background(FBTheme.background)
        .navigationTitle("Device")
        .navigationBarTitleDisplayMode(.inline)
        .tint(FBTheme.accent)
    }

    @ViewBuilder
    private func featureRow(_ title: String, detail: String, on: Bool) -> some View {
        HStack(spacing: 10) {
            Image(systemName: on ? "heart.fill" : "xmark")
                .font(.caption.weight(.black))
                .foregroundStyle(on ? FBTheme.accent : FBTheme.muted)
                .frame(width: 18)
            VStack(alignment: .leading, spacing: 1) {
                Text(title)
                    .font(.system(size: 13, weight: .bold, design: .rounded))
                    .foregroundStyle(FBTheme.cream)
                Text(detail)
                    .font(.system(size: 11, weight: .medium, design: .rounded))
                    .foregroundStyle(FBTheme.muted)
            }
            Spacer()
        }
    }
}
