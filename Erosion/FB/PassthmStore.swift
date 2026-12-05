//
//  PassthmStore.swift
//  femboycustomise
//
//  .passthm files are zipped TelephonyUI key caches. This store keeps imported
//  themes around so you can preview and re-apply them without picking the file again.
//

import Combine
import Foundation
import SwiftUI
import UIKit

struct PassthmTheme: Identifiable {
    let id: UUID
    var name: String
    var url: URL
    var images: [String: Data]
    var importedAt: Date

    var keyCount: Int { images.count }

    var preview: UIImage? {
        for key in ["5", "2", "1", "0", "*", "#"] {
            if let data = images[key], let image = UIImage(data: data) {
                return image
            }
        }
        return images.values.first.flatMap(UIImage.init(data:))
    }

    func image(for key: String) -> UIImage? {
        images[key].flatMap(UIImage.init(data:))
    }
}

@MainActor
final class PassthmStore: ObservableObject {
    static let shared = PassthmStore()

    @Published private(set) var themes: [PassthmTheme] = []
    @Published var isBusy = false
    @Published var lastError: String?

    private let folder: URL = {
        let url = URL.documentsDirectory.appendingPathComponent("PasscodeThemes", isDirectory: true)
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }()

    private init() {
        reload()
    }

    func reload() {
        let files = (try? fm.contentsOfDirectory(at: folder, includingPropertiesForKeys: [.contentModificationDateKey])) ?? []
        themes = files
            .filter { ["passthm", "passtheme", "zip"].contains($0.pathExtension.lowercased()) }
            .compactMap { parseTheme(at: $0) }
            .sorted { $0.importedAt > $1.importedAt }
    }

    @discardableResult
    func importTheme(at url: URL) -> PassthmTheme? {
        isBusy = true
        lastError = nil
        defer { isBusy = false }

        let stop = url.startAccessingSecurityScopedResource()
        defer { if stop { url.stopAccessingSecurityScopedResource() } }

        let safeName = url.deletingPathExtension().lastPathComponent
            .replacingOccurrences(of: "/", with: "-")
            .replacingOccurrences(of: ":", with: "-")
        let destination = folder.appendingPathComponent("\(safeName)-\(UUID().uuidString.prefix(6)).passthm")
        do {
            try fm.copyItem(at: url, to: destination)
        } catch {
            lastError = "could not copy the theme: \(error.localizedDescription)"
            return nil
        }

        guard let theme = parseTheme(at: destination) else {
            try? fm.removeItem(at: destination)
            return nil
        }
        themes.insert(theme, at: 0)
        Haptic.shared.play(.soft)
        return theme
    }

    func apply(_ theme: PassthmTheme) -> Bool {
        lastError = nil
        let hash = UserDefaults.standard.string(forKey: "mpContainerHash") ?? ""
        guard !hash.isEmpty else {
            lastError = "phone container hash is missing. fetch containers on the home screen first."
            return false
        }
        let container = "/var/mobile/Containers/Data/Application/\(hash)"
        let cache = "\(container)/Library/Caches/TelephonyUI-10"

        if !fm.isWritableFile(atPath: cache) {
            let result = wq.grantAccess(path: cache)
            guard result.0 else {
                lastError = "could not access the Phone cache: \(result.2)"
                return false
            }
        }

        let regCode = Self.regCode(in: cache)
        var wrote = 0
        for (raw, data) in theme.images {
            for fileName in Self.fileNames(for: raw, regCode: regCode) {
                let target = URL(fileURLWithPath: cache).appendingPathComponent(fileName)
                do {
                    try data.write(to: target, options: .atomic)
                    wrote += 1
                } catch {
                    lastError = "failed writing \(fileName): \(error.localizedDescription)"
                }
            }
        }

        guard wrote > 0 else {
            if lastError == nil { lastError = "no recognizable keypad images in this theme." }
            return false
        }
        Haptic.shared.play(.soft)
        return true
    }

    func resetKeypads() -> Bool {
        lastError = nil
        let hash = UserDefaults.standard.string(forKey: "mpContainerHash") ?? ""
        guard !hash.isEmpty else {
            lastError = "phone container hash is missing."
            return false
        }
        let cache = "/var/mobile/Containers/Data/Application/\(hash)/Library/Caches/TelephonyUI-10"
        if !fm.isWritableFile(atPath: cache) {
            let result = wq.grantAccess(path: cache)
            guard result.0 else {
                lastError = "could not access the Phone cache: \(result.2)"
                return false
            }
        }
        do {
            for file in try fm.contentsOfDirectory(at: URL(fileURLWithPath: cache), includingPropertiesForKeys: nil) {
                try fm.removeItem(at: file)
            }
            Haptic.shared.play(.soft)
            return true
        } catch {
            lastError = "reset failed: \(error.localizedDescription)"
            return false
        }
    }

    func delete(_ theme: PassthmTheme) {
        try? fm.removeItem(at: theme.url)
        themes.removeAll { $0.id == theme.id }
    }

    private func parseTheme(at url: URL) -> PassthmTheme? {
        let temp = URL.temporaryDirectory.appendingPathComponent("FBTheme-\(UUID().uuidString)", isDirectory: true)
        do {
            try fm.createDirectory(at: temp, withIntermediateDirectories: true)
            try Compression.shared.extract(path: url, to: temp)
        } catch {
            lastError = "could not unpack the theme: \(error.localizedDescription)"
            try? fm.removeItem(at: temp)
            return nil
        }
        defer { try? fm.removeItem(at: temp) }

        guard let telephonyFolder = Self.findTelephonyFolder(in: temp) else {
            lastError = "no TelephonyUI folder found inside this theme."
            return nil
        }

        let desiredAppearance = UIScreen.main.traitCollection.userInterfaceStyle == .dark ? "white" : "mask"
        let files = (try? fm.contentsOfDirectory(at: telephonyFolder, includingPropertiesForKeys: nil)) ?? []
        var images: [String: Data] = [:]
        var appearances: [String: String] = [:]

        for file in files {
            let ext = file.pathExtension.lowercased()
            guard ["png", "jpg", "jpeg"].contains(ext) else { continue }

            let base = file.deletingPathExtension().lastPathComponent
            let parts = base.split(separator: "-", omittingEmptySubsequences: true).map(String.init)
            guard parts.count >= 2 else { continue }

            let keyToken = parts[1].lowercased()
            guard let key = Self.canonicalKey(keyToken) else { continue }

            let last = base.lowercased()
            let appearance: String
            if last.contains("white") {
                appearance = "white"
            } else if last.contains("mask") {
                appearance = "mask"
            } else {
                appearance = "other"
            }

            guard let data = try? Data(contentsOf: file) else { continue }
            if appearances[key] == desiredAppearance { continue }
            if appearances[key] == nil || appearance == desiredAppearance {
                images[key] = data
                appearances[key] = appearance
            }
        }

        guard !images.isEmpty else {
            lastError = "no recognizable keys were found in this .passthm."
            return nil
        }

        let attrs = try? fm.attributesOfItem(atPath: url.path)
        let date = attrs?[.creationDate] as? Date ?? Date()
        return PassthmTheme(
            id: UUID(),
            name: url.deletingPathExtension().lastPathComponent,
            url: url,
            images: images,
            importedAt: date
        )
    }

    private static func findTelephonyFolder(in root: URL, depth: Int = 0) -> URL? {
        let items = (try? fm.contentsOfDirectory(at: root, includingPropertiesForKeys: [.isDirectoryKey])) ?? []
        let names = ["telephonyui-8", "telephonyui-9", "telephonyui-10"]

        if let direct = items.first(where: {
            names.contains($0.lastPathComponent.lowercased()) && isDirectory($0)
        }) {
            return direct
        }

        guard depth < 3 else { return nil }
        for item in items where isDirectory(item) {
            if let found = findTelephonyFolder(in: item, depth: depth + 1) {
                return found
            }
        }
        return nil
    }

    private static func isDirectory(_ url: URL) -> Bool {
        guard let values = try? url.resourceValues(forKeys: [.isDirectoryKey]) else { return false }
        return values.isDirectory == true
    }

    private static func canonicalKey(_ token: String) -> String? {
        switch token {
        case "1", "2", "3", "4", "5", "6", "7", "8", "9", "0", "*", "#":
            return token
        case "star":
            return "*"
        case "pound", "hash":
            return "#"
        default:
            return nil
        }
    }

    private static func regCode(in cache: String) -> String {
        let files = (try? fm.contentsOfDirectory(atPath: cache)) ?? []
        guard let first = files.first(where: { $0.contains("-") }),
              let prefix = first.split(separator: "-").first else {
            return "other"
        }
        return String(prefix)
    }

    private static func fileNames(for key: String, regCode: String) -> [String] {
        let patterns: [String: String] = [
            "1": "-1-",
            "2": "-2-A B C",
            "3": "-3-D E F",
            "4": "-4-G H I",
            "5": "-5-J K L",
            "6": "-6-M N O",
            "7": "-7-P Q R S",
            "8": "-8-T U V",
            "9": "-9-W X Y Z",
            "0": "-0-+",
            "*": "-*-",
            "#": "-#-"
        ]
        guard let pattern = patterns[key] else { return [] }
        let suffixes = [
            "--mask.png",
            "--white.png",
            "-hi-mask.png",
            "-hi-white.png",
            "--white-bold.png",
            "--mask-bold.png"
        ]
        return suffixes.map { "\(regCode)\(pattern)\($0)" }
    }
}
