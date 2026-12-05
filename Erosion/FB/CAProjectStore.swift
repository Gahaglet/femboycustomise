//
//  CAProjectStore.swift
//  femboycustomise
//
//  Imports CAPlayground .ca projects, keeps them on-device, and turns them into
//  .tendies archives without leaving the phone.
//

import Combine
import Foundation
import SwiftUI
import UIKit

struct CAProject: Identifiable, Codable, Hashable {
    var id: UUID
    var name: String
    var folderName: String
    var importedAt: Date
    var hasBackground: Bool
    var hasFloating: Bool
    var hasWallpaper: Bool
    var previewRelativePath: String?

    var isGyro: Bool { hasWallpaper && !hasBackground }

    var layerSummary: String {
        var layers: [String] = []
        if hasBackground { layers.append("background") }
        if hasFloating { layers.append("floating") }
        if hasWallpaper { layers.append("wallpaper") }
        return layers.isEmpty ? "unknown layers" : layers.joined(separator: " + ")
    }
}

@MainActor
final class CAProjectStore: ObservableObject {
    static let shared = CAProjectStore()

    @Published private(set) var projects: [CAProject] = []
    @Published var isBusy = false
    @Published var lastError: String?

    private let rootFolder: URL
    private let projectsFolder: URL
    private let indexURL: URL
    private let cache = NSCache<NSString, UIImage>()

    private init() {
        let root = URL.documentsDirectory.appendingPathComponent("CAStudio", isDirectory: true)
        rootFolder = root
        projectsFolder = root.appendingPathComponent("Projects", isDirectory: true)
        indexURL = root.appendingPathComponent("projects.json")
        try? FileManager.default.createDirectory(at: projectsFolder, withIntermediateDirectories: true)
        load()
    }

    func projectURL(for project: CAProject) -> URL {
        projectsFolder.appendingPathComponent(project.folderName, isDirectory: true)
    }

    func preview(for project: CAProject) -> UIImage? {
        let key = project.id.uuidString as NSString
        if let cached = cache.object(forKey: key) { return cached }

        let folder = projectURL(for: project)
        if let relative = project.previewRelativePath {
            let url = folder.appendingPathComponent(relative)
            if let image = UIImage(contentsOfFile: url.path) {
                cache.setObject(image, forKey: key)
                return image
            }
        }

        if let url = Self.largestImage(in: folder), let image = UIImage(contentsOfFile: url.path) {
            cache.setObject(image, forKey: key)
            return image
        }
        return nil
    }

    @discardableResult
    func importProject(at url: URL) -> CAProject? {
        isBusy = true
        lastError = nil
        defer { isBusy = false }

        let stop = url.startAccessingSecurityScopedResource()
        defer { if stop { url.stopAccessingSecurityScopedResource() } }

        let temp = URL.temporaryDirectory.appendingPathComponent("FBCA-\(UUID().uuidString)", isDirectory: true)
        try? fm.createDirectory(at: temp, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: temp) }

        var isDirectory: ObjCBool = false
        guard fm.fileExists(atPath: url.path, isDirectory: &isDirectory) else {
            lastError = "that file disappeared before it could be read."
            return nil
        }

        let unpacked: URL
        if isDirectory.boolValue {
            unpacked = url
        } else {
            let destination = temp.appendingPathComponent("unpacked", isDirectory: true)
            do {
                try fm.createDirectory(at: destination, withIntermediateDirectories: true)
                try Compression.shared.extract(path: url, to: destination)
                unpacked = destination
            } catch {
                lastError = "could not unpack the .ca file: \(error.localizedDescription)"
                return nil
            }
        }

        let caFolders = Self.findCAFolders(in: unpacked)
        guard !caFolders.isEmpty else {
            lastError = "no .ca folders were found. export a CAPlayground project and try again."
            return nil
        }

        let commonParent = Self.commonParent(of: caFolders.map { $0.deletingLastPathComponent() }) ?? unpacked
        let title = url.deletingPathExtension().lastPathComponent.isEmpty
            ? "untitled project"
            : url.deletingPathExtension().lastPathComponent

        let id = UUID()
        let folderName = "\(id.uuidString).ca"
        let destination = projectsFolder.appendingPathComponent(folderName, isDirectory: true)
        do {
            try fm.createDirectory(at: destination, withIntermediateDirectories: true)
            if isDirectory.boolValue && url.pathExtension.lowercased() == "ca" {
                // The person picked a .ca folder itself. Keep that folder intact
                // instead of copying its siblings from the parent directory.
                try fm.copyItem(at: url, to: destination.appendingPathComponent(url.lastPathComponent))
            } else {
                let children = try fm.contentsOfDirectory(at: commonParent, includingPropertiesForKeys: nil)
                for child in children where child.lastPathComponent != ".DS_Store" && child.lastPathComponent != "__MACOSX" {
                    try fm.copyItem(at: child, to: destination.appendingPathComponent(child.lastPathComponent))
                }
            }
        } catch {
            lastError = "could not save the project: \(error.localizedDescription)"
            try? fm.removeItem(at: destination)
            return nil
        }

        let hasBackground = Self.hasCA(named: "background", in: destination)
        let hasFloating = Self.hasCA(named: "floating", in: destination)
        let hasWallpaper = Self.hasCA(named: "wallpaper", in: destination)

        guard hasBackground || hasWallpaper else {
            lastError = "this project has no Background.ca or Wallpaper.ca."
            try? fm.removeItem(at: destination)
            return nil
        }

        var previewRelativePath: String?
        if let previewURL = Self.largestImage(in: destination) {
            previewRelativePath = previewURL.path.replacingOccurrences(of: destination.path + "/", with: "")
        }

        let project = CAProject(
            id: id,
            name: title,
            folderName: folderName,
            importedAt: Date(),
            hasBackground: hasBackground,
            hasFloating: hasFloating,
            hasWallpaper: hasWallpaper,
            previewRelativePath: previewRelativePath
        )
        projects.insert(project, at: 0)
        save()
        Haptic.shared.play(.soft)
        return project
    }

    func delete(_ project: CAProject) {
        try? fm.removeItem(at: projectURL(for: project))
        cache.removeObject(forKey: project.id.uuidString as NSString)
        projects.removeAll { $0.id == project.id }
        save()
    }

    func buildTendies(for project: CAProject, displayName: String? = nil) throws -> URL {
        try TendiesBuilder.build(
            projectRoot: projectURL(for: project),
            name: displayName ?? project.name,
            gyro: project.isGyro
        )
    }

    // MARK: - index

    private func load() {
        guard let data = try? Data(contentsOf: indexURL),
              let decoded = try? JSONDecoder().decode([CAProject].self, from: data) else {
            projects = []
            return
        }
        projects = decoded.filter { fm.fileExists(atPath: projectURL(for: $0).path) }
    }

    private func save() {
        guard let data = try? JSONEncoder().encode(projects) else { return }
        try? data.write(to: indexURL, options: .atomic)
    }

    // MARK: - scanning

    private static func findCAFolders(in root: URL) -> [URL] {
        guard let enumerator = fm.enumerator(
            at: root,
            includingPropertiesForKeys: [.isDirectoryKey],
            options: [.skipsHiddenFiles, .skipsPackageDescendants]
        ) else { return [] }

        var folders: [URL] = []
        for case let url as URL in enumerator {
            guard url.pathExtension.lowercased() == "ca" else { continue }
            guard let values = try? url.resourceValues(forKeys: [.isDirectoryKey]),
                  values.isDirectory == true else { continue }
            if url.pathComponents.contains("__MACOSX") { continue }
            folders.append(url)
        }
        return folders
    }

    private static func hasCA(named token: String, in root: URL) -> Bool {
        findCAFolders(in: root).contains { $0.lastPathComponent.lowercased().contains(token) }
    }

    private static func commonParent(of urls: [URL]) -> URL? {
        guard var common = urls.first?.standardizedFileURL.pathComponents else { return nil }
        for url in urls.dropFirst() {
            let parts = url.standardizedFileURL.pathComponents
            var count = 0
            while count < common.count && count < parts.count && common[count] == parts[count] {
                count += 1
            }
            common = Array(common.prefix(count))
        }
        guard !common.isEmpty else { return nil }
        return URL(fileURLWithPath: NSString.path(withComponents: common))
    }

    static func largestImage(in root: URL) -> URL? {
        guard let enumerator = fm.enumerator(
            at: root,
            includingPropertiesForKeys: [.isRegularFileKey, .fileSizeKey],
            options: [.skipsHiddenFiles, .skipsPackageDescendants]
        ) else { return nil }

        var best: (URL, Int)?
        for case let url as URL in enumerator {
            let ext = url.pathExtension.lowercased()
            guard ["png", "jpg", "jpeg", "heic", "webp"].contains(ext) else { continue }
            let size = (try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0
            if best == nil || size > best!.1 {
                best = (url, size)
            }
        }
        return best?.0
    }
}
