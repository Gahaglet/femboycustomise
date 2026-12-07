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
    static func buildStatic(
        image: UIImage,
        name: String,
        particleImage: UIImage? = nil,
        particles: ParticleSettings? = nil
    ) throws -> URL {
        if let particleImage, let particles {
            return try buildLiveWallpaper(
                background: image,
                name: name,
                particleImage: particleImage,
                settings: particles
            )
        }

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

    /// Particle-only wallpaper: a black ParameterizedCA canvas with the sprite
    /// layers in Floating.
    static func buildParticle(image: UIImage, name: String, settings: ParticleSettings) throws -> URL {
        try buildLiveWallpaper(
            background: nil,
            name: name,
            particleImage: image,
            settings: settings
        )
    }

    /// Photo + particles, or particles alone. Uses the ParameterizedCA template
    /// so PosterBoard renders BACKGROUND and FLOATING in one live CA document.
    private static func buildLiveWallpaper(
        background: UIImage?,
        name: String,
        particleImage: UIImage,
        settings: ParticleSettings
    ) throws -> URL {
        let sprite = ParticlePlanner.prepare(particleImage)
        guard let spritePNG = sprite.pngData() else {
            throw TendiesBuilderError.emptyImage
        }

        let work = try makeWorkFolder()
        let root = work.appendingPathComponent("payload", isDirectory: true)
        let wallpaper = try extractTemplate(gyro: true, to: root)

        guard let ca = findCA(in: wallpaper, containing: "wallpaper") else {
            throw TendiesBuilderError.brokenTemplate
        }

        try replaceContents(of: ca, with: nil)
        let assets = ca.appendingPathComponent("assets", isDirectory: true)
        try fm.createDirectory(at: assets, withIntermediateDirectories: true)

        try liveManifest.write(
            to: ca.appendingPathComponent("assetManifest.caml"),
            atomically: true,
            encoding: .utf8
        )
        try liveIndex.write(
            to: ca.appendingPathComponent("index.xml"),
            atomically: true,
            encoding: .utf8
        )
        let main = liveMain(background: background, sprite: sprite, settings: settings)
        try main.write(
            to: ca.appendingPathComponent("main.caml"),
            atomically: true,
            encoding: .utf8
        )

        if let background, let png = background.pngData() {
            try png.write(to: assets.appendingPathComponent("background.png"), options: .atomic)
        }
        try spritePNG.write(to: assets.appendingPathComponent("particle.png"), options: .atomic)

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

    // MARK: - parameterized photo / particle document

    private static let liveManifest = """
    <?xml version="1.0" encoding="UTF-8"?>

    <caml xmlns="http://www.apple.com/CoreAnimation/1.0">
      <MicaAssetManifest>
        <modules type="NSArray"/>
      </MicaAssetManifest>
    </caml>
    """

    private static let liveIndex = """
    <?xml version="1.0" encoding="UTF-8"?>
    <!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
    <plist version="1.0">
    <dict>
    \t<key>assetManifest</key>
    \t<string>assetManifest.caml</string>
    \t<key>documentHeight</key>
    \t<real>844</real>
    \t<key>documentResizesToView</key>
    \t<false/>
    \t<key>documentWidth</key>
    \t<real>390</real>
    \t<key>geometryFlipped</key>
    \t<false/>
    \t<key>loopEnd</key>
    \t<real>+infinity</real>
    \t<key>loopStart</key>
    \t<real>0.0</real>
    \t<key>loopingEnabled</key>
    \t<true/>
    \t<key>rootDocument</key>
    \t<string>main.caml</string>
    \t<key>scalesToFitInPlayer</key>
    \t<true/>
    </dict>
    </plist>
    """

    private static func liveMain(
        background: UIImage?,
        sprite: UIImage,
        settings: ParticleSettings
    ) -> String {
        let docW = 390.0
        let docH = 844.0

        var backgroundLayer = ""
        if background != nil {
            backgroundLayer = """
                  <CALayer id="bg" name="BG" bounds="0 0 390 844" position="195 422" geometryFlipped="0" masksToBounds="0" opacity="1" transform="rotate(0deg)" cornerRadius="0" allowsEdgeAntialiasing="1" allowsGroupOpacity="1" contentsFormat="RGBA8" cornerCurve="circular">
                    <contents>
                      <CGImage src="assets/background.png"/>
                    </contents>
                  </CALayer>

            """
        }

        let plans = ParticlePlanner.plans(sprite: sprite, settings: settings)
        var particleLayers = ""
        for (index, plan) in plans.enumerated() {
            particleLayers += particleLayerXML(plan, index: index, docHeight: docH)
        }

        return """
        <?xml version="1.0" encoding="UTF-8"?>
        <caml xmlns="http://www.apple.com/CoreAnimation/1.0">
          <CALayer id="__capRootLayer__" name="Root Layer" bounds="0 0 \(num(docW)) \(num(docH))" position="195 422" geometryFlipped="0" opacity="1" transform="rotate(0deg)" backgroundColor="0 0 0 1" cornerRadius="0" allowsEdgeAntialiasing="1" allowsGroupOpacity="1" contentsFormat="RGBA8" cornerCurve="circular">
            <style>
              <wallpaperBackgroundAssetNames type="NSArray"/>
              <wallpaperFloatingAssetNames type="NSArray"/>
              <wallpaperParallaxGroups type="NSArray"/>
              <wallpaperPropertyGroups type="NSArray"/>
            </style>
            <sublayers>
              <CALayer id="background" name="BACKGROUND" bounds="0 0 \(num(docW)) \(num(docH))" position="195 422" geometryFlipped="0" masksToBounds="0" opacity="1" transform="rotate(0deg)" cornerRadius="0" allowsEdgeAntialiasing="1" allowsGroupOpacity="1" contentsFormat="RGBA8" cornerCurve="circular">
                <sublayers>
        \(backgroundLayer)        </sublayers>
              </CALayer>
              <CALayer id="floating" name="FLOATING" bounds="0 0 \(num(docW)) \(num(docH))" position="195 422" geometryFlipped="0" masksToBounds="0" opacity="1" transform="rotate(0deg)" cornerRadius="0" allowsEdgeAntialiasing="1" allowsGroupOpacity="1" contentsFormat="RGBA8" cornerCurve="circular">
                <sublayers>
        \(particleLayers)        </sublayers>
              </CALayer>
            </sublayers>
          </CALayer>
        </caml>
        """
    }

    private static func particleLayerXML(
        _ plan: ParticlePlan,
        index: Int,
        docHeight: Double
    ) -> String {
        // The planner runs in UIKit coordinates (y down). CAML uses y up.
        let startY = docHeight - Double(plan.start.y)
        let endY = docHeight - Double(plan.end.y)
        let width = Double(plan.size.width)
        let height = Double(plan.size.height)

        var animations = animationXML(
            keyPath: "position.y",
            values: [startY, endY],
            keyTimes: nil,
            plan: plan
        )

        let dx = plan.end.x - plan.start.x
        if abs(dx) > 0.5 || plan.sway > 0 {
            let values: [Double]
            if plan.sway > 0 {
                values = [
                    Double(plan.start.x),
                    Double(plan.start.x + dx * 0.33 + plan.sway),
                    Double(plan.start.x + dx * 0.66 - plan.sway),
                    Double(plan.end.x)
                ]
            } else {
                values = [Double(plan.start.x), Double(plan.end.x)]
            }
            animations += animationXML(
                keyPath: "position.x",
                values: values,
                keyTimes: plan.sway > 0 ? [0, 0.33, 0.66, 1] : nil,
                plan: plan
            )
        }

        if abs(plan.spin) > 0.01 {
            animations += animationXML(
                keyPath: "transform.rotation.z",
                values: [0, -plan.spin],
                keyTimes: nil,
                plan: plan
            )
        }

        animations += animationXML(
            keyPath: "opacity",
            values: [0, plan.opacity, plan.opacity, 0],
            keyTimes: [0, 0.07, 0.93, 1],
            plan: plan
        )

        return """
              <CALayer id="p\(index)" name="particle \(index)" bounds="0 0 \(num(width)) \(num(height))" position="\(num(Double(plan.start.x))) \(num(startY))" geometryFlipped="0" masksToBounds="0" opacity="\(num(plan.opacity))" transform.rotation.z="0" transform="rotate(0deg)" cornerRadius="0" allowsEdgeAntialiasing="1" allowsGroupOpacity="1" contentsFormat="RGBA8" cornerCurve="circular">
                <contents>
                  <CGImage src="assets/particle.png"/>
                </contents>
                <animations>
        \(animations)        </animations>
              </CALayer>

        """
    }

    private static func animationXML(
        keyPath: String,
        values: [Double],
        keyTimes: [Double]?,
        plan: ParticlePlan
    ) -> String {
        let valueXML = values
            .map { "          <real value=\"\(num($0))\"/>" }
            .joined(separator: "\n")

        var keyTimesXML = ""
        if let keyTimes, keyTimes.count == values.count {
            let items = keyTimes
                .map { "          <real value=\"\(num($0))\"/>" }
                .joined(separator: "\n")
            keyTimesXML = """
                    <keyTimes>
            \(items)
                    </keyTimes>
            """
        }

        return """
                <animation key="animation-\(keyPath)" type="CAKeyframeAnimation" keyPath="\(keyPath)" autoreverses="0" beginTime="1e-100" timeOffset="\(num(plan.delay))" duration="\(num(plan.duration))" removedOnCompletion="0" repeatCount="inf" repeatDuration="inf" fillMode="both" calculationMode="linear" timingFunction="linear">
                  <values>
        \(valueXML)
                  </values>
        \(keyTimesXML)        </animation>

        """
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
