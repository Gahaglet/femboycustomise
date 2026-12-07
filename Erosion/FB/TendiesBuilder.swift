//
//  TendiesBuilder.swift
//  femboycustomise
//
//  Turns a static image or a CAPlayground project into a PosterBoard-ready
//  .tendies archive, using the same LayeredAnimation / ParameterizedCA templates
//  CAPlayground ships.
//

import Foundation
import UIKit

enum TendiesBuilderError: LocalizedError {
    case missingTemplate
    case brokenTemplate
    case noBackground
    case noWallpaper
    case emptyImage
    case failedToZip(String)

    var errorDescription: String? {
        switch self {
        case .missingTemplate:
            return "the bundled .tendies template is missing."
        case .brokenTemplate:
            return "the .tendies template is broken."
        case .noBackground:
            return "this project has no Background.ca. layered wallpapers need one."
        case .noWallpaper:
            return "this project has no Wallpaper.ca. gyro wallpapers need one."
        case .emptyImage:
            return "the image could not be encoded as PNG."
        case .failedToZip(let message):
            return "could not build the archive: \(message)"
        }
    }
}

enum TendiesBuilder {
    static func buildStatic(image: UIImage, name: String) throws -> URL {
        guard let png = image.pngData() else { throw TendiesBuilderError.emptyImage }

        let work = try makeWorkFolder()
        let root = work.appendingPathComponent("payload", isDirectory: true)
        let wallpaper = try extractTemplate(gyro: false, to: root)

        guard let background = findCA(in: wallpaper, containing: "background"),
              let floating = findCA(in: wallpaper, containing: "floating"),
              let foreground = findCA(in: wallpaper, containing: "foreground") else {
            throw TendiesBuilderError.brokenTemplate
        }

        let genericIndex = try Data(contentsOf: background.appendingPathComponent("index.xml"))
        let genericManifest = try Data(contentsOf: background.appendingPathComponent("assetManifest.caml"))

        try replaceContents(of: background, with: nil)
        try writeImageCA(at: background, png: png, index: genericIndex, manifest: genericManifest)
        try writeEmptyCA(at: floating, index: genericIndex, manifest: genericManifest)
        try writeEmptyCA(at: foreground, index: genericIndex, manifest: genericManifest)

        try updateWallpaperPlist(in: root, name: name)
        try writeLicense(in: root)
        return try zipRoot(root, name: name)
    }

    static func buildParticle(image: UIImage, name: String, settings: ParticleSettings) throws -> URL {
        guard let png = particlePNG(from: image) else { throw TendiesBuilderError.emptyImage }

        let work = try makeWorkFolder()
        let root = work.appendingPathComponent("payload", isDirectory: true)
        let wallpaper = try extractTemplate(gyro: false, to: root)

        guard let background = findCA(in: wallpaper, containing: "background"),
              let floating = findCA(in: wallpaper, containing: "floating"),
              let foreground = findCA(in: wallpaper, containing: "foreground") else {
            throw TendiesBuilderError.brokenTemplate
        }

        let genericIndex = try Data(contentsOf: background.appendingPathComponent("index.xml"))
        let genericManifest = try Data(contentsOf: background.appendingPathComponent("assetManifest.caml"))

        try replaceContents(of: background, with: nil)
        try writeEmitterCA(
            at: background,
            png: png,
            index: genericIndex,
            manifest: genericManifest,
            settings: settings
        )
        try writeEmptyCA(at: floating, index: genericIndex, manifest: genericManifest)
        try writeEmptyCA(at: foreground, index: genericIndex, manifest: genericManifest)

        try updateWallpaperPlist(in: root, name: name)
        try writeLicense(in: root)
        return try zipRoot(root, name: name)
    }

    static func build(projectRoot: URL, name: String, gyro: Bool) throws -> URL {
        let work = try makeWorkFolder()
        let root = work.appendingPathComponent("payload", isDirectory: true)
        let wallpaper = try extractTemplate(gyro: gyro, to: root)

        if gyro {
            guard let source = findCA(in: projectRoot, containing: "wallpaper") else {
                throw TendiesBuilderError.noWallpaper
            }
            guard let destination = findCA(in: wallpaper, containing: "wallpaper") else {
                throw TendiesBuilderError.brokenTemplate
            }
            try replaceContents(of: destination, with: source)
        } else {
            guard let backgroundSource = findCA(in: projectRoot, containing: "background") else {
                throw TendiesBuilderError.noBackground
            }
            guard let backgroundDestination = findCA(in: wallpaper, containing: "background") else {
                throw TendiesBuilderError.brokenTemplate
            }
            try replaceContents(of: backgroundDestination, with: backgroundSource)

            if let floatingSource = findCA(in: projectRoot, containing: "floating"),
               let floatingDestination = findCA(in: wallpaper, containing: "floating") {
                try replaceContents(of: floatingDestination, with: floatingSource)
            } else if let floatingDestination = findCA(in: wallpaper, containing: "floating") {
                emptyTemplateCA(floatingDestination)
            }

            if let foregroundSource = findCA(in: projectRoot, containing: "foreground"),
               let foregroundDestination = findCA(in: wallpaper, containing: "foreground") {
                try replaceContents(of: foregroundDestination, with: foregroundSource)
            } else if let foregroundDestination = findCA(in: wallpaper, containing: "foreground") {
                // Never leave the template's WWDC artwork visible when the
                // project has no foreground layer of its own.
                emptyTemplateCA(foregroundDestination)
            }
        }

        try updateWallpaperPlist(in: root, name: name)
        try writeLicense(in: root)
        return try zipRoot(root, name: name)
    }

    // MARK: - template plumbing

    private static func makeWorkFolder() throws -> URL {
        let work = URL.temporaryDirectory.appendingPathComponent("FBTendies-\(UUID().uuidString)", isDirectory: true)
        try fm.createDirectory(at: work, withIntermediateDirectories: true)
        return work
    }

    private static func extractTemplate(gyro: Bool, to root: URL) throws -> URL {
        let resource = gyro ? "gyro_template" : "tendies_template"
        guard let template = Bundle.main.url(forResource: resource, withExtension: "zip") else {
            throw TendiesBuilderError.missingTemplate
        }
        try fm.createDirectory(at: root, withIntermediateDirectories: true)
        try Compression.shared.extract(path: template, to: root)
        cleanJunk(in: root)

        guard let wallpaper = findWallpaperFolder(in: root) else {
            throw TendiesBuilderError.brokenTemplate
        }
        return wallpaper
    }

    /// CAPlayground exports occasionally carry macOS junk. It confuses Erosion's
    /// descriptor scanner, so strip it before zipping.
    private static func cleanJunk(in root: URL) {
        guard let enumerator = fm.enumerator(
            at: root,
            includingPropertiesForKeys: [.isDirectoryKey],
            options: []
        ) else { return }

        var trash: [URL] = []
        for case let url as URL in enumerator {
            let name = url.lastPathComponent
            if name == ".DS_Store" || name == "__MACOSX" {
                trash.append(url)
                if name == "__MACOSX" {
                    enumerator.skipDescendants()
                }
            }
        }
        for url in trash {
            try? fm.removeItem(at: url)
        }
    }

    private static func findWallpaperFolder(in root: URL) -> URL? {
        guard let enumerator = fm.enumerator(
            at: root,
            includingPropertiesForKeys: [.isDirectoryKey],
            options: [.skipsHiddenFiles]
        ) else { return nil }

        for case let url as URL in enumerator {
            guard url.pathExtension.lowercased() == "wallpaper",
                  let values = try? url.resourceValues(forKeys: [.isDirectoryKey]),
                  values.isDirectory == true else { continue }
            if fm.fileExists(atPath: url.appendingPathComponent("Wallpaper.plist").path) {
                return url
            }
        }
        return nil
    }

    private static func findCA(in root: URL, containing token: String) -> URL? {
        guard let enumerator = fm.enumerator(
            at: root,
            includingPropertiesForKeys: [.isDirectoryKey],
            options: [.skipsHiddenFiles]
        ) else { return nil }

        for case let url as URL in enumerator {
            guard url.pathExtension.lowercased() == "ca",
                  let values = try? url.resourceValues(forKeys: [.isDirectoryKey]),
                  values.isDirectory == true else { continue }
            if url.lastPathComponent.lowercased().contains(token) {
                return url
            }
        }
        return nil
    }

    private static func replaceContents(of destination: URL, with source: URL?) throws {
        let existing = (try? fm.contentsOfDirectory(at: destination, includingPropertiesForKeys: nil)) ?? []
        for item in existing {
            try? fm.removeItem(at: item)
        }
        guard let source else { return }

        let items = try fm.contentsOfDirectory(at: source, includingPropertiesForKeys: nil)
        for item in items where item.lastPathComponent != ".DS_Store" {
            try fm.copyItem(at: item, to: destination.appendingPathComponent(item.lastPathComponent))
        }
    }

    private static func writeImageCA(at ca: URL, png: Data, index: Data, manifest: Data) throws {
        try writeEmptyCA(at: ca, index: index, manifest: manifest)
        let assets = ca.appendingPathComponent("assets", isDirectory: true)
        try fm.createDirectory(at: assets, withIntermediateDirectories: true)
        try png.write(to: assets.appendingPathComponent("wallpaper.png"), options: .atomic)

        let main = """
        <?xml version="1.0" encoding="UTF-8"?>
        <caml xmlns="http://www.apple.com/CoreAnimation/1.0">
          <CALayer id="#1" allowsEdgeAntialiasing="1" allowsGroupOpacity="1" bounds="0 0 390 844" contentsFormat="RGBA8" geometryFlipped="0" name="femboycustomise background" position="195 422" speed="1">
            <contents>
              <CGImage src="assets/wallpaper.png"/>
            </contents>
          </CALayer>
        </caml>
        """
        try main.write(to: ca.appendingPathComponent("main.caml"), atomically: true, encoding: .utf8)
    }

    private static func writeEmitterCA(
        at ca: URL,
        png: Data,
        index: Data,
        manifest: Data,
        settings: ParticleSettings
    ) throws {
        try index.write(to: ca.appendingPathComponent("index.xml"), options: .atomic)
        try manifest.write(to: ca.appendingPathComponent("assetManifest.caml"), options: .atomic)

        let assets = ca.appendingPathComponent("assets", isDirectory: true)
        try fm.createDirectory(at: assets, withIntermediateDirectories: true)
        try png.write(to: assets.appendingPathComponent("particle.png"), options: .atomic)

        let speed = settings.speed
        let lifetime = max(4.0, 980.0 / max(speed, 20))
        let spread = settings.spreadDegrees * .pi / 180
        let longitude = settings.direction.camlLongitude
        // Keep the on-screen particle count roughly constant: slow sprites live
        // longer, so they need fewer births per second.
        let birthRate = max(4.0, min(30.0, 14.0 * speed / 95.0))
        let scale = settings.size
        let gravity = -speed * 0.10

        let main = """
        <?xml version="1.0" encoding="UTF-8"?>
        <caml xmlns="http://www.apple.com/CoreAnimation/1.0">
          <CALayer id="#1" allowsEdgeAntialiasing="1" allowsGroupOpacity="1" bounds="0 0 390 844" contentsFormat="RGBA8" geometryFlipped="0" name="femboycustomise particles" position="195 422" speed="1">
            <sublayers>
              <CAEmitterLayer id="emitter" name="particles" bounds="0 0 390 844" position="195 422" geometryFlipped="0" masksToBounds="0" opacity="1" emitterPosition="195 860" emitterSize="520 26" emitterShape="rectangle" emitterMode="volume" renderMode="unordered" birthRate="1">
                <emitterCells>
                  <CAEmitterCell id="cell-0" name="particle" enabled="1" color="1 1 1" contentsScale="1" birthRate="\(num(birthRate))" lifetime="\(num(lifetime))" lifetimeRange="\(num(lifetime * 0.35))" velocity="\(num(speed))" velocityRange="\(num(speed * 0.16))" emissionRange="\(num(spread))" emissionLongitude="\(num(longitude))" emissionLatitude="0" scale="\(num(scale))" scaleRange="\(num(scale * 0.22))" scaleSpeed="-0.01" alphaRange="0.25" alphaSpeed="\(num(-1.0 / lifetime))" spin="0" spinRange="0.8" xAcceleration="0" yAcceleration="\(num(gravity))">
                    <contents><CGImage src="assets/particle.png"/></contents>
                  </CAEmitterCell>
                </emitterCells>
              </CAEmitterLayer>
            </sublayers>
          </CALayer>
        </caml>
        """
        try main.write(to: ca.appendingPathComponent("main.caml"), atomically: true, encoding: .utf8)
    }

    /// The template expects a small square-ish particle. Keep the .tendies light
    /// and the scale slider predictable by capping the longest side at 128 pt.
    private static func particlePNG(from image: UIImage) -> Data? {
        let maxSide: CGFloat = 128
        let source = image.size.width > 0 && image.size.height > 0
            ? image.size
            : CGSize(width: maxSide, height: maxSide)
        let factor = min(1, maxSide / max(source.width, source.height))
        let size = CGSize(
            width: max(1, floor(source.width * factor)),
            height: max(1, floor(source.height * factor))
        )

        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 1
        format.opaque = false
        let rendered = UIGraphicsImageRenderer(size: size, format: format).image { _ in
            image.draw(in: CGRect(origin: .zero, size: size))
        }
        return rendered.pngData()
    }

    private static func num(_ value: Double) -> String {
        String(format: "%.6g", value)
    }

    private static func writeEmptyCA(at ca: URL, index: Data, manifest: Data) throws {
        try index.write(to: ca.appendingPathComponent("index.xml"), options: .atomic)
        try manifest.write(to: ca.appendingPathComponent("assetManifest.caml"), options: .atomic)

        let main = """
        <?xml version="1.0" encoding="UTF-8"?>
        <caml xmlns="http://www.apple.com/CoreAnimation/1.0">
          <CALayer id="#1" allowsEdgeAntialiasing="1" allowsGroupOpacity="1" bounds="0 0 390 844" contentsFormat="RGBA8" geometryFlipped="0" name="femboycustomise empty" position="195 422" speed="1">
            <backgroundColor value="0 0 0" opacity="0"/>
          </CALayer>
        </caml>
        """
        try main.write(to: ca.appendingPathComponent("main.caml"), atomically: true, encoding: .utf8)
    }

    private static func emptyTemplateCA(_ ca: URL) {
        guard let index = try? Data(contentsOf: ca.appendingPathComponent("index.xml")),
              let manifest = try? Data(contentsOf: ca.appendingPathComponent("assetManifest.caml")) else {
            return
        }
        try? replaceContents(of: ca, with: nil)
        try? writeEmptyCA(at: ca, index: index, manifest: manifest)
    }

    // MARK: - metadata

    private static func updateWallpaperPlist(in root: URL, name: String) throws {
        guard let enumerator = fm.enumerator(
            at: root,
            includingPropertiesForKeys: nil,
            options: [.skipsHiddenFiles]
        ) else { throw TendiesBuilderError.brokenTemplate }

        var wallpaperPlist: URL?
        var descriptorIDFile: URL?
        var userInfoFile: URL?

        for case let url as URL in enumerator {
            switch url.lastPathComponent {
            case "Wallpaper.plist":
                wallpaperPlist = url
            case "com.apple.posterkit.provider.descriptor.identifier":
                descriptorIDFile = url
            case "com.apple.posterkit.provider.contents.userInfo":
                userInfoFile = url
            default:
                continue
            }
        }

        let identifier = Int.random(in: 10000...99999)
        if let wallpaperPlist,
           let data = try? Data(contentsOf: wallpaperPlist),
           var plist = try? PropertyListSerialization.propertyList(from: data, options: [], format: nil) as? [String: Any] {
            plist["name"] = name
            plist["family"] = "FemboyCustomise"
            plist["identifier"] = identifier
            plist.removeValue(forKey: "productTypes")

            if var assets = plist["assets"] as? [String: Any],
               var lockAndHome = assets["lockAndHome"] as? [String: Any],
               var def = lockAndHome["default"] as? [String: Any] {
                def["name"] = name
                def["identifier"] = identifier
                lockAndHome["default"] = def
                assets["lockAndHome"] = lockAndHome
                plist["assets"] = assets
            }

            if let newData = try? PropertyListSerialization.data(fromPropertyList: plist, format: .binary, options: 0) {
                try newData.write(to: wallpaperPlist, options: .atomic)
            }
        }

        if let descriptorIDFile {
            try String(identifier).data(using: .utf8)?.write(to: descriptorIDFile, options: .atomic)
        }

        if let userInfoFile,
           let data = try? Data(contentsOf: userInfoFile),
           var plist = try? PropertyListSerialization.propertyList(from: data, options: [], format: nil) as? [String: Any] {
            plist["wallpaperRepresentingIdentifier"] = identifier
            if let newData = try? PropertyListSerialization.data(fromPropertyList: plist, format: .binary, options: 0) {
                try newData.write(to: userInfoFile, options: .atomic)
            }
        }
    }

    private static func writeLicense(in root: URL) throws {
        let license = """
        Generated with femboycustomise.

        This .tendies archive contains a PosterBoard template derived from CAPlayground
        (https://github.com/CAPlayground/CAPlayground), licensed CC BY-NC-SA 4.0.
        The app itself is based on Erosion, licensed GPLv3.

        Please do not redistribute artwork you do not own.
        """
        // Keep this outside descriptors/: Erosion treats every top-level file in
        // that folder as a wallpaper descriptor.
        try license.write(to: root.appendingPathComponent("README-femboycustomise.txt"), atomically: true, encoding: .utf8)
    }

    // MARK: - zipping

    private static func zipRoot(_ root: URL, name: String) throws -> URL {
        let scratch = root.appendingPathComponent(".fbtmp-\(UUID().uuidString).zip")
        let children = try fm.contentsOfDirectory(at: root, includingPropertiesForKeys: nil)
            .filter { $0.lastPathComponent != scratch.lastPathComponent && $0.lastPathComponent != ".DS_Store" }

        do {
            try Compression.shared.compress(paths: children, outputPath: scratch, format: .zip)
        } catch {
            throw TendiesBuilderError.failedToZip(error.localizedDescription)
        }

        let outputFolder = URL.documentsDirectory.appendingPathComponent("Generated", isDirectory: true)
        try fm.createDirIfNeeded(at: outputFolder)
        let safe = sanitize(name)
        let destination = outputFolder.appendingPathComponent("\(safe)-\(Int.random(in: 100...999)).tendies")
        if fm.fileExists(atPath: destination.path) {
            try fm.removeItem(at: destination)
        }
        try fm.moveItem(at: scratch, to: destination)
        try? fm.removeItem(at: root.deletingLastPathComponent())
        return destination
    }

    static func sanitize(_ name: String) -> String {
        let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "-_ "))
        let cleaned = name.unicodeScalars.map { allowed.contains($0) ? String($0) : "-" }.joined()
        let text = cleaned.trimmingCharacters(in: .whitespacesAndNewlines)
        return text.isEmpty ? "femboy-wallpaper" : text.replacingOccurrences(of: " ", with: "-")
    }
}
