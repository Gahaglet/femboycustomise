//
//  LayeredProject.swift
//  femboycustomise
//
//  Native LayeredAnimation projects: photos, GIFs and simple shapes arranged
//  on the 390 x 844 canvas, with per-state overrides for Locked / Unlock /
//  Sleep (always-on display).
//

import Combine
import Foundation
import ImageIO
import SwiftUI
import UIKit
import UniformTypeIdentifiers

enum FBLayerView: String, Codable, CaseIterable, Identifiable {
    case background
    case floating
    case foreground

    var id: String { rawValue }

    var title: String {
        switch self {
        case .background: return "background"
        case .floating: return "floating"
        case .foreground: return "foreground"
        }
    }
}

enum FBLayerState: String, Codable, CaseIterable, Identifiable {
    case locked = "Locked"
    case unlock = "Unlock"
    case sleep = "Sleep"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .locked: return "lock"
        case .unlock: return "home"
        case .sleep: return "aod"
        }
    }

    var longTitle: String {
        switch self {
        case .locked: return "locked"
        case .unlock: return "unlocked / home"
        case .sleep: return "always-on display"
        }
    }
}

enum FBLayerKind: String, Codable, CaseIterable {
    case photo
    case gif
    case shape

    var title: String {
        switch self {
        case .photo: return "photo"
        case .gif: return "gif"
        case .shape: return "shape"
        }
    }

    var symbol: String {
        switch self {
        case .photo: return "photo.fill"
        case .gif: return "rectangle.stack.fill"
        case .shape: return "square.on.circle"
        }
    }
}

enum FBShapeStyle: String, Codable, CaseIterable, Identifiable {
    case rounded
    case capsule
    case circle

    var id: String { rawValue }

    var title: String {
        switch self {
        case .rounded: return "rounded"
        case .capsule: return "capsule"
        case .circle: return "circle"
        }
    }
}

struct FBColor: Codable, Hashable {
    var red: Double
    var green: Double
    var blue: Double
    var alpha: Double

    init(_ red: Double, _ green: Double, _ blue: Double, _ alpha: Double = 1) {
        self.red = red
        self.green = green
        self.blue = blue
        self.alpha = alpha
    }

    init(_ color: Color) {
        let ui = UIColor(color)
        var r: CGFloat = 0
        var g: CGFloat = 0
        var b: CGFloat = 0
        var a: CGFloat = 1
        if ui.getRed(&r, green: &g, blue: &b, alpha: &a) {
            self.init(Double(r), Double(g), Double(b), Double(a))
        } else {
            self.init(0, 0, 0, 1)
        }
    }

    static let black = FBColor(0, 0, 0)
    static let nearBlack = FBColor(0.031, 0.033, 0.038)
    static let silver = FBColor(0.84, 0.86, 0.90)
    static let clear = FBColor(0, 0, 0, 0)

    var swiftUIColor: Color {
        Color(.sRGB, red: red, green: green, blue: blue, opacity: alpha)
    }

    var camlValue: String {
        String(format: "%.6g %.6g %.6g", red, green, blue)
    }
}

struct FBStateValues: Codable, Hashable {
    var hidden: Bool = false
    var opacity: Double? = nil
    var offsetX: Double = 0
    var offsetY: Double = 0
    var scale: Double = 1
    var rotation: Double = 0

    var hasPositionOverride: Bool { offsetX != 0 || offsetY != 0 }
    var hasScaleOverride: Bool { scale != 1 }
    var hasRotationOverride: Bool { rotation != 0 }
    var hasOpacityOverride: Bool { hidden || opacity != nil }
}

struct FBLayer: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var name: String
    var kind: FBLayerKind
    var view: FBLayerView = .floating

    /// Photo file name, or the GIF frame prefix. Shapes have no asset.
    var assetName: String?
    var frameCount: Int = 0
    var fps: Double = 12

    /// Center point on the 390 x 844 canvas, in points.
    var centerX: Double = 195
    var centerY: Double = 422
    var width: Double = 180
    var height: Double = 180
    var rotation: Double = 0
    var opacity: Double = 1
    var cornerRadius: Double = 0

    var shape: FBShapeStyle = .rounded
    var fill: FBColor = .silver
    var borderWidth: Double = 0
    var borderColor: FBColor = .clear

    /// Keyed by FBLayerState.rawValue. A missing state means "same as base".
    var states: [String: FBStateValues] = [:]

    var frame: CGRect {
        CGRect(
            x: CGFloat(centerX - width / 2),
            y: CGFloat(centerY - height / 2),
            width: CGFloat(width),
            height: CGFloat(height)
        )
    }

    /// The first drawable file for the editor preview.
    var previewAssetName: String? {
        switch kind {
        case .photo:
            return assetName
        case .gif:
            return assetName.map { "\($0)-0.png" }
        case .shape:
            return nil
        }
    }

    func stateValues(_ state: FBLayerState) -> FBStateValues {
        states[state.rawValue] ?? FBStateValues()
    }

    mutating func setStateValues(_ values: FBStateValues, for state: FBLayerState) {
        states[state.rawValue] = values
    }

    func effectiveCenter(for state: FBLayerState) -> CGPoint {
        let values = stateValues(state)
        return CGPoint(
            x: CGFloat(centerX + values.offsetX),
            y: CGFloat(centerY + values.offsetY)
        )
    }

    func effectiveOpacity(for state: FBLayerState) -> Double {
        let values = stateValues(state)
        if values.hidden { return 0 }
        return values.opacity ?? opacity
    }

    func effectiveScale(for state: FBLayerState) -> Double {
        stateValues(state).scale
    }

    func effectiveRotation(for state: FBLayerState) -> Double {
        rotation + stateValues(state).rotation
    }

    var effectiveCornerRadius: Double {
        switch kind {
        case .shape:
            switch shape {
            case .rounded: return max(0, min(cornerRadius, min(width, height) / 2))
            case .capsule, .circle: return min(width, height) / 2
            }
        case .photo, .gif:
            return max(0, min(cornerRadius, min(width, height) / 2))
        }
    }
}

struct FBLayeredProject: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var name: String
    var folderName: String
    var createdAt: Date = Date()
    var updatedAt: Date = Date()
    var background: FBColor = .nearBlack
    var layers: [FBLayer] = []

    /// Optional live particle sprite stored in the project assets folder.
    /// Both fields are optional so project.json files written before particles
    /// were added still decode.
    var particleSpriteName: String? = nil
    var particleSettings: ParticleSettings? = nil

    var layerSummary: String {
        let photos = layers.filter { $0.kind == .photo }.count
        let gifs = layers.filter { $0.kind == .gif }.count
        let shapes = layers.filter { $0.kind == .shape }.count
        var parts: [String] = []
        if photos > 0 { parts.append("\(photos) photo\(photos == 1 ? "" : "s")") }
        if gifs > 0 { parts.append("\(gifs) gif\(gifs == 1 ? "" : "s")") }
        if shapes > 0 { parts.append("\(shapes) shape\(shapes == 1 ? "" : "s")") }
        if particleSpriteName != nil { parts.append("particles") }
        return parts.isEmpty ? "empty canvas" : parts.joined(separator: " + ")
    }
}

@MainActor
final class LayeredProjectStore: ObservableObject {
    static let shared = LayeredProjectStore()

    @Published private(set) var projects: [FBLayeredProject] = []
    @Published var lastError: String?

    private let rootFolder: URL
    private let projectsFolder: URL
    private let indexURL: URL
    private let imageCache = NSCache<NSString, UIImage>()

    private init() {
        let root = URL.documentsDirectory.appendingPathComponent("LayerStudio", isDirectory: true)
        rootFolder = root
        projectsFolder = root.appendingPathComponent("Projects", isDirectory: true)
        indexURL = root.appendingPathComponent("projects.json")
        try? fm.createDirectory(at: projectsFolder, withIntermediateDirectories: true)
        load()
    }

    func projectURL(for project: FBLayeredProject) -> URL {
        projectsFolder.appendingPathComponent(project.folderName, isDirectory: true)
    }

    func assetsURL(for project: FBLayeredProject) -> URL {
        projectURL(for: project).appendingPathComponent("assets", isDirectory: true)
    }

    func create(name: String) -> FBLayeredProject {
        let clean = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let title = clean.isEmpty ? "untitled layers" : clean
        let id = UUID()
        let project = FBLayeredProject(
            id: id,
            name: title,
            folderName: id.uuidString
        )
        let assets = assetsURL(for: project)
        try? fm.createDirectory(at: assets, withIntermediateDirectories: true)
        projects.insert(project, at: 0)
        saveIndex()
        return project
    }

    func save(_ project: FBLayeredProject) {
        var updated = project
        updated.updatedAt = Date()
        if let index = projects.firstIndex(where: { $0.id == updated.id }) {
            projects[index] = updated
        } else {
            projects.insert(updated, at: 0)
        }
        let url = projectURL(for: updated).appendingPathComponent("project.json")
        try? fm.createDirectory(at: projectURL(for: updated), withIntermediateDirectories: true)
        if let data = try? JSONEncoder().encode(updated) {
            try? data.write(to: url, options: .atomic)
        }
        saveIndex()
    }

    func delete(_ project: FBLayeredProject) {
        try? fm.removeItem(at: projectURL(for: project))
        imageCache.removeAllObjects()
        projects.removeAll { $0.id == project.id }
        saveIndex()
    }

    func image(for project: FBLayeredProject, assetName: String?) -> UIImage? {
        guard let assetName else { return nil }
        let key = "\(project.id.uuidString)/\(assetName)" as NSString
        if let cached = imageCache.object(forKey: key) { return cached }
        let url = assetsURL(for: project).appendingPathComponent(assetName)
        guard let image = UIImage(contentsOfFile: url.path) else { return nil }
        imageCache.setObject(image, forKey: key)
        return image
    }

    @discardableResult
    func importParticle(data: Data, into project: FBLayeredProject) -> String? {
        guard let image = UIImage(data: data) else {
            lastError = "that particle image could not be decoded."
            return nil
        }
        let prepared = ParticlePlanner.prepare(image)
        guard let png = prepared.pngData() else {
            lastError = "the particle image could not be encoded."
            return nil
        }
        let name = "particle-\(UUID().uuidString).png"
        let assets = assetsURL(for: project)
        try? fm.createDirectory(at: assets, withIntermediateDirectories: true)
        do {
            try png.write(to: assets.appendingPathComponent(name), options: .atomic)
        } catch {
            lastError = "the particle image could not be saved: \(error.localizedDescription)"
            return nil
        }
        return name
    }

    @discardableResult
    func importPhoto(data: Data, into project: FBLayeredProject) -> (name: String, size: CGSize)? {
        guard let image = UIImage(data: data) else {
            lastError = "that image could not be decoded."
            return nil
        }
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 1
        format.opaque = false
        format.preferredRange = .standard

        let maxSize = CGSize(width: 1170, height: 2532)
        let ratio = min(1, maxSize.width / max(image.size.width, 1), maxSize.height / max(image.size.height, 1))
        let target = CGSize(width: max(1, image.size.width * ratio), height: max(1, image.size.height * ratio))
        let normalized = UIGraphicsImageRenderer(size: target, format: format).image { _ in
            image.draw(in: CGRect(origin: .zero, size: target))
        }
        guard let png = normalized.pngData() else {
            lastError = "the image could not be encoded."
            return nil
        }
        let name = "photo-\(UUID().uuidString).png"
        let assets = assetsURL(for: project)
        try? fm.createDirectory(at: assets, withIntermediateDirectories: true)
        do {
            try png.write(to: assets.appendingPathComponent(name), options: .atomic)
        } catch {
            lastError = "the image could not be saved: \(error.localizedDescription)"
            return nil
        }
        return (name, target)
    }

    @discardableResult
    func importGIF(data: Data, into project: FBLayeredProject) -> (prefix: String, frames: Int, fps: Double, size: CGSize)? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else {
            lastError = "that gif could not be read."
            return nil
        }
        let count = min(CGImageSourceGetCount(source), 24)
        guard count > 0 else {
            lastError = "that gif has no frames."
            return nil
        }

        var fps: Double = 12
        if let properties = CGImageSourceCopyProperties(source, nil) as? [String: Any],
           let gif = properties[kCGImagePropertyGIFDictionary as String] as? [String: Any],
           let delay = gif[kCGImagePropertyGIFDelayTime as String] as? Double,
           delay > 0 {
            fps = min(30, max(2, 1 / delay))
        }

        let prefix = "gif-\(UUID().uuidString)"
        let assets = assetsURL(for: project)
        try? fm.createDirectory(at: assets, withIntermediateDirectories: true)

        var firstSize: CGSize = .zero
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 1
        format.opaque = false
        format.preferredRange = .standard

        for index in 0..<count {
            guard let cg = CGImageSourceCreateImageAtIndex(source, index, nil) else { continue }
            let image = UIImage(cgImage: cg)
            if firstSize == .zero { firstSize = image.size }
            let maxSize = CGSize(width: 780, height: 1688)
            let ratio = min(1, maxSize.width / max(image.size.width, 1), maxSize.height / max(image.size.height, 1))
            let target = CGSize(width: max(1, image.size.width * ratio), height: max(1, image.size.height * ratio))
            let normalized = UIGraphicsImageRenderer(size: target, format: format).image { _ in
                image.draw(in: CGRect(origin: .zero, size: target))
            }
            guard let png = normalized.pngData() else { continue }
            try? png.write(to: assets.appendingPathComponent("\(prefix)-\(index).png"), options: .atomic)
        }

        guard firstSize != .zero else {
            lastError = "the gif frames could not be decoded."
            return nil
        }
        return (prefix, count, fps, firstSize)
    }

    func build(_ project: FBLayeredProject) throws -> URL {
        try TendiesBuilder.build(
            layeredProject: project,
            assetsFolder: assetsURL(for: project),
            name: project.name
        )
    }

    // MARK: - index

    private func load() {
        guard let data = try? Data(contentsOf: indexURL),
              let decoded = try? JSONDecoder().decode([FBLayeredProject].self, from: data) else {
            projects = []
            return
        }
        projects = decoded.filter { fm.fileExists(atPath: projectURL(for: $0).path) }
    }

    private func saveIndex() {
        guard let data = try? JSONEncoder().encode(projects) else { return }
        try? data.write(to: indexURL, options: .atomic)
    }
}
