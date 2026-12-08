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
    case invalidPackage(String)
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
        case .invalidPackage(let message):
            return "the wallpaper package is incomplete: \(message)"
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
        try buildLayered(
            photo: image,
            particleImage: particleImage,
            settings: particles,
            name: name
        )
    }

    /// Particle-only wallpaper: a black background with the sprite layers in
    /// the live Floating view.
    static func buildParticle(image: UIImage, name: String, settings: ParticleSettings) throws -> URL {
        try buildLayered(
            photo: nil,
            particleImage: image,
            settings: settings,
            name: name
        )
    }

    /// Photo, particles, or both. The photo is a normal Background sublayer and
    /// the particles are Floating sublayers, matching the two proven
    /// LayeredAnimation layouts. The old code put the photo on the Background
    /// root's <contents>, which no working sample does.
    private static func buildLayered(
        photo: UIImage?,
        particleImage: UIImage?,
        settings: ParticleSettings?,
        name: String
    ) throws -> URL {
        guard photo != nil || (particleImage != nil && settings != nil) else {
            throw TendiesBuilderError.emptyImage
        }

        let work = try makeWorkFolder()
        let root = work.appendingPathComponent("payload", isDirectory: true)
        let wallpaper = try extractTemplate(gyro: false, to: root)

        guard let background = findCA(in: wallpaper, containing: "background"),
              let floating = findCA(in: wallpaper, containing: "floating") else {
            throw TendiesBuilderError.brokenTemplate
        }

        // A full-screen photo belongs on a sublayer of Background, exactly where
        // a CAPlayground image layer lives. Keep the root's <contents> empty;
        // no working sample puts artwork there. Particles stay in Floating so
        // they keep moving over the photo.
        let backgroundAssets = background.appendingPathComponent("assets", isDirectory: true)
        try fm.createDirectory(at: backgroundAssets, withIntermediateDirectories: true)

        var photoPNG: Data?
        if let photo {
            photoPNG = screenPNG(photo)
            guard let photoPNG else { throw TendiesBuilderError.emptyImage }
            try photoPNG.write(to: backgroundAssets.appendingPathComponent("wallpaper.png"), options: .atomic)
        }

        let floatingAssets = floating.appendingPathComponent("assets", isDirectory: true)
        try fm.createDirectory(at: floatingAssets, withIntermediateDirectories: true)

        var sprite: UIImage?
        if let particleImage, let settings, particleImage.size != .zero {
            sprite = ParticlePlanner.prepare(particleImage)
            guard let spritePNG = sprite?.pngData() else {
                throw TendiesBuilderError.emptyImage
            }
            try spritePNG.write(to: floatingAssets.appendingPathComponent("particle.png"), options: .atomic)
        }

        try layeredBackgroundMain(hasPhoto: photoPNG != nil).write(
            to: background.appendingPathComponent("main.caml"),
            atomically: true,
            encoding: .utf8
        )

        try layeredFloatingMain(
            sprite: sprite,
            settings: settings
        ).write(
            to: floating.appendingPathComponent("main.caml"),
            atomically: true,
            encoding: .utf8
        )
        try layeredIndex.write(
            to: floating.appendingPathComponent("index.xml"),
            atomically: true,
            encoding: .utf8
        )

        try updateWallpaperPlist(in: root, name: name)
        try validatePackage(in: root)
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

    // MARK: - layered photo / particle document

    private static let layeredStateBlocks = """
      <scriptComponents/>
      <states>
        <LKState name="Locked">
          <elements/>
        </LKState>
        <LKState name="Unlock">
          <elements/>
        </LKState>
        <LKState name="Sleep">
          <elements/>
        </LKState>
      </states>
      <stateTransitions>
        <LKStateTransition fromState="*" toState="Unlock"><elements/></LKStateTransition>
        <LKStateTransition fromState="Unlock" toState="*"><elements/></LKStateTransition>
        <LKStateTransition fromState="*" toState="Locked"><elements/></LKStateTransition>
        <LKStateTransition fromState="Locked" toState="*"><elements/></LKStateTransition>
        <LKStateTransition fromState="*" toState="Sleep"><elements/></LKStateTransition>
        <LKStateTransition fromState="Sleep" toState="*"><elements/></LKStateTransition>
      </stateTransitions>
    """

    /// Minimal CA index used by the working image-in-Floating wallpapers. The
    /// CAPlayground index carries editor-only guides and a manifest entry that
    /// are not needed at render time.
    private static let layeredIndex = """
    <?xml version="1.0" encoding="UTF-8"?>
    <!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
    <plist version="1.0">
    <dict>
    \t<key>rootDocument</key>
    \t<string>main.caml</string>
    </dict>
    </plist>
    """

    /// A full-screen photo is a normal sublayer of the Background root, the
    /// same shape CAPlayground writes for an image layer. Keep the root layer's
    /// <contents> empty, as every working sample does. The root stays unflipped
    /// so CAML y grows downward, like UIKit and CAPlayground.
    private static func layeredBackgroundMain(hasPhoto: Bool) -> String {
        var photoLayer = ""
        if hasPhoto {
            photoLayer = """
                  <CALayer name="Photo" bounds="0 0 390 844" position="195 422" allowsEdgeAntialiasing="1" allowsGroupOpacity="1" contentsFormat="RGBA8" cornerCurve="circular">
                    <contents>
                      <CGImage src="assets/wallpaper.png"/>
                    </contents>
                  </CALayer>

            """
        }

        return """
        <?xml version="1.0" encoding="UTF-8"?>
        <caml xmlns="http://www.apple.com/CoreAnimation/1.0">
          <CALayer id="#1" allowsEdgeAntialiasing="1" allowsGroupOpacity="1" bounds="0 0 390 844" contentsFormat="RGBA8" cornerCurve="circular" geometryFlipped="0" hidden="0" name="Root Layer" position="195 422" speed="1">
            <backgroundColor value="0 0 0"/>
            <sublayers>
        \(photoLayer)    </sublayers>
            <scriptObject relativePath="/assets/Root_Layer.js" src="assets/Root_Layer.js"/>
        \(layeredStateBlocks)
          </CALayer>
        </caml>
        """
    }

    /// Particles live in Floating, above the photo. The root is unflipped, and
    /// the planner already works in top-down coordinates, so no y conversion.
    private static func layeredFloatingMain(
        sprite: UIImage?,
        settings: ParticleSettings?
    ) -> String {
        var particleLayers = ""
        if let sprite, let settings {
            let plans = ParticlePlanner.plans(sprite: sprite, settings: settings, canvas: CGSize(width: 390, height: 844))
            for (index, plan) in plans.enumerated() {
                particleLayers += particleLayerXML(plan, index: index)
            }
        }

        return """
        <?xml version="1.0" encoding="UTF-8"?>
        <caml xmlns="http://www.apple.com/CoreAnimation/1.0">
          <CALayer id="1" allowsEdgeAntialiasing="1" allowsGroupOpacity="1" bounds="0 0 390 844" contentsFormat="RGBA8" cornerCurve="circular" hidden="0" name="Root Layer" position="195 422">
            <sublayers>
        \(particleLayers)    </sublayers>
        \(layeredStateBlocks)
          </CALayer>
        </caml>
        """
    }

    private static func particleLayerXML(
        _ plan: ParticlePlan,
        index: Int
    ) -> String {
        // The planner runs in UIKit coordinates (y down). The Floating root is
        // unflipped, so CAML y also grows downward; keep the values as they are.
        let startY = Double(plan.start.y)
        let endY = Double(plan.end.y)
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

    /// Flatten the editor canvas to the exact 390x844 poster geometry, in
    /// sRGB, with an opaque black base. Wide-gamut/HDR photo PNGs are a known
    /// source of blank CAML contents on device.
    private static func screenPNG(_ image: UIImage) -> Data? {
        let size = CGSize(width: 390, height: 844)
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 3
        format.opaque = true
        format.preferredRange = .standard
        let normalized = UIGraphicsImageRenderer(size: size, format: format).image { context in
            UIColor.black.setFill()
            context.fill(CGRect(origin: .zero, size: size))
            image.draw(in: CGRect(origin: .zero, size: size))
        }
        return normalized.pngData()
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
        var wallpaperFolderName: String?
        var descriptorIDFile: URL?
        var userInfoFile: URL?

        for case let url as URL in enumerator {
            switch url.lastPathComponent {
            case "Wallpaper.plist":
                wallpaperPlist = url
                wallpaperFolderName = url.deletingLastPathComponent().lastPathComponent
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
            plist["wallpaperRepresentingIdentifier"] = String(identifier)
            if let wallpaperFolderName {
                plist["wallpaperRepresentingFileName"] = wallpaperFolderName
            }
            if let newData = try? PropertyListSerialization.data(fromPropertyList: plist, format: .binary, options: 0) {
                try newData.write(to: userInfoFile, options: .atomic)
            }
        }
    }

    /// Catch the two failures that otherwise only show up as a black screen on
    /// device: a CAML layer that references a missing asset, and a Wallpaper
    /// plist whose asset identifier does not match its outer identifier.
    private static func validatePackage(in root: URL) throws {
        guard let enumerator = fm.enumerator(
            at: root,
            includingPropertiesForKeys: [.isDirectoryKey],
            options: [.skipsHiddenFiles]
        ) else {
            throw TendiesBuilderError.invalidPackage("the payload could not be read.")
        }

        var caFolders: [URL] = []
        var wallpaperPlists: [URL] = []

        for case let url as URL in enumerator {
            if url.lastPathComponent == "Wallpaper.plist" {
                wallpaperPlists.append(url)
                continue
            }
            guard url.pathExtension.lowercased() == "ca",
                  let values = try? url.resourceValues(forKeys: [.isDirectoryKey]),
                  values.isDirectory == true else { continue }
            caFolders.append(url)
            enumerator.skipDescendants()
        }

        guard !caFolders.isEmpty else {
            throw TendiesBuilderError.invalidPackage("no Core Animation folder was written.")
        }
        guard !wallpaperPlists.isEmpty else {
            throw TendiesBuilderError.invalidPackage("no Wallpaper.plist was written.")
        }

        for ca in caFolders {
            try validateCA(ca)
        }
        for plistURL in wallpaperPlists {
            try validateWallpaperPlist(plistURL)
            try validateDescriptorIdentifiers(for: plistURL)
        }
    }

    private static func validateCA(_ ca: URL) throws {
        for name in ["main.caml", "index.xml"] {
            let url = ca.appendingPathComponent(name)
            guard let data = try? Data(contentsOf: url),
                  !data.isEmpty,
                  XMLParser(data: data).parse() else {
                throw TendiesBuilderError.invalidPackage("\(name) is missing or malformed in \(ca.lastPathComponent).")
            }
        }

        let manifest = ca.appendingPathComponent("assetManifest.caml")
        if let data = try? Data(contentsOf: manifest), !data.isEmpty {
            guard XMLParser(data: data).parse() else {
                throw TendiesBuilderError.invalidPackage("assetManifest.caml is malformed in \(ca.lastPathComponent).")
            }
        }

        guard let mainData = try? Data(contentsOf: ca.appendingPathComponent("main.caml")),
              let main = String(data: mainData, encoding: .utf8),
              let regex = try? NSRegularExpression(pattern: #"src=\"([^\"]+)\""#) else {
            throw TendiesBuilderError.invalidPackage("main.caml could not be inspected in \(ca.lastPathComponent).")
        }

        let ns = main as NSString
        for match in regex.matches(in: main, range: NSRange(location: 0, length: ns.length)) {
            let src = ns.substring(with: match.range(at: 1))
            guard !src.isEmpty else { continue }
            guard fm.fileExists(atPath: ca.appendingPathComponent(src).path) else {
                throw TendiesBuilderError.invalidPackage("\(src) is missing from \(ca.lastPathComponent).")
            }
        }
    }

    private static func validateWallpaperPlist(_ url: URL) throws {
        guard let data = try? Data(contentsOf: url),
              let plist = try? PropertyListSerialization.propertyList(from: data, options: [], format: nil) as? [String: Any] else {
            throw TendiesBuilderError.invalidPackage("Wallpaper.plist could not be read.")
        }
        guard let identifier = plist["identifier"] else {
            throw TendiesBuilderError.invalidPackage("Wallpaper.plist has no identifier.")
        }

        let directory = url.deletingLastPathComponent()
        guard let assets = plist["assets"] as? [String: Any], !assets.isEmpty else {
            throw TendiesBuilderError.invalidPackage("Wallpaper.plist has no assets.")
        }

        for (assetKey, assetValue) in assets {
            guard let variants = assetValue as? [String: Any] else { continue }
            for (variantKey, variantValue) in variants {
                guard let definition = variantValue as? [String: Any] else { continue }
                let label = "\(assetKey).\(variantKey)"

                if let definitionID = definition["identifier"], "\(definitionID)" != "\(identifier)" {
                    throw TendiesBuilderError.invalidPackage("\(label) identifier does not match the wallpaper identifier.")
                }

                if let fileName = definition["assetFileName"] as? String {
                    guard fm.fileExists(atPath: directory.appendingPathComponent(fileName).path) else {
                        throw TendiesBuilderError.invalidPackage("\(fileName) is missing for \(label).")
                    }
                }

                for key in ["backgroundAnimationFileName", "floatingAnimationFileNameKey", "foregroundAnimationFileName"] {
                    guard let folder = definition[key] as? String, !folder.isEmpty else { continue }
                    let main = directory.appendingPathComponent(folder).appendingPathComponent("main.caml")
                    guard fm.fileExists(atPath: main.path) else {
                        throw TendiesBuilderError.invalidPackage("\(folder) is missing for \(label).")
                    }
                }
            }
        }
    }

    /// PosterBoard pairs a descriptor with its wallpaper by identifier. The
    /// descriptor file, Wallpaper.plist and userInfo must all carry the same
    /// value, otherwise the wallpaper renders black even when the CA is valid.
    private static func validateDescriptorIdentifiers(for wallpaperPlist: URL) throws {
        guard let data = try? Data(contentsOf: wallpaperPlist),
              let plist = try? PropertyListSerialization.propertyList(from: data, options: [], format: nil) as? [String: Any],
              let identifier = plist["identifier"] else {
            throw TendiesBuilderError.invalidPackage("Wallpaper.plist has no identifier.")
        }

        let wallpaperFolder = wallpaperPlist.deletingLastPathComponent()
        let contents = wallpaperFolder.deletingLastPathComponent()
        let userInfo = contents.appendingPathComponent("com.apple.posterkit.provider.contents.userInfo")
        guard let infoData = try? Data(contentsOf: userInfo),
              let info = try? PropertyListSerialization.propertyList(from: infoData, options: [], format: nil) as? [String: Any],
              let infoID = info["wallpaperRepresentingIdentifier"],
              "\(infoID)" == "\(identifier)" else {
            throw TendiesBuilderError.invalidPackage("userInfo identifier does not match Wallpaper.plist.")
        }
        if let fileName = info["wallpaperRepresentingFileName"] as? String,
           fileName != wallpaperFolder.lastPathComponent {
            throw TendiesBuilderError.invalidPackage("userInfo wallpaper filename does not match the wallpaper folder.")
        }

        var directory = wallpaperFolder
        var descriptorRoot: URL?
        for _ in 0..<6 {
            if fm.fileExists(atPath: directory.appendingPathComponent("com.apple.posterkit.provider.descriptor.identifier").path) {
                descriptorRoot = directory
                break
            }
            directory = directory.deletingLastPathComponent()
        }
        guard let descriptorRoot,
              let idData = try? Data(contentsOf: descriptorRoot.appendingPathComponent("com.apple.posterkit.provider.descriptor.identifier")),
              let descriptorID = String(data: idData, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines),
              descriptorID == "\(identifier)" else {
            throw TendiesBuilderError.invalidPackage("descriptor identifier does not match Wallpaper.plist.")
        }
    }

    // MARK: - native layered projects

    /// Builds a LayeredAnimation wallpaper from the in-app layer editor. Every
    /// view keeps the template's index.xml and asset manifest; only main.caml
    /// and the assets are replaced. Photos, GIF frames and shapes are written as
    /// normal CALayer sublayers, and per-state values become LKStateSetValue
    /// entries for Locked / Unlock / Sleep.
    static func build(
        layeredProject project: FBLayeredProject,
        assetsFolder: URL,
        name: String
    ) throws -> URL {
        guard !project.layers.isEmpty else { throw TendiesBuilderError.emptyImage }

        let work = try makeWorkFolder()
        let root = work.appendingPathComponent("payload", isDirectory: true)
        let wallpaper = try extractTemplate(gyro: false, to: root)

        guard let background = findCA(in: wallpaper, containing: "background"),
              let floating = findCA(in: wallpaper, containing: "floating"),
              let foreground = findCA(in: wallpaper, containing: "foreground") else {
            throw TendiesBuilderError.brokenTemplate
        }

        let views: [(FBLayerView, URL)] = [
            (.background, background),
            (.floating, floating),
            (.foreground, foreground)
        ]

        for (view, ca) in views {
            let layers = project.layers.filter { $0.view == view }
            try writeLayeredAssets(for: layers, to: ca, source: assetsFolder)
            let xml = layeredDocument(
                view: view,
                layers: layers,
                background: project.background
            )
            try xml.write(
                to: ca.appendingPathComponent("main.caml"),
                atomically: true,
                encoding: .utf8
            )
        }

        try updateWallpaperPlist(in: root, name: name)
        try validatePackage(in: root)
        try writeLicense(in: root)
        return try zipRoot(root, name: name)
    }

    private static func writeLayeredAssets(
        for layers: [FBLayer],
        to ca: URL,
        source: URL
    ) throws {
        let assets = ca.appendingPathComponent("assets", isDirectory: true)
        try? fm.removeItem(at: assets)
        try fm.createDirectory(at: assets, withIntermediateDirectories: true)

        for layer in layers {
            switch layer.kind {
            case .shape:
                continue
            case .photo:
                guard let asset = layer.assetName else {
                    throw TendiesBuilderError.invalidPackage("a photo layer has no file.")
                }
                try copyLayeredAsset(named: asset, from: source, to: assets)
            case .gif:
                guard let prefix = layer.assetName, layer.frameCount > 0 else {
                    throw TendiesBuilderError.invalidPackage("a gif layer has no frames.")
                }
                for index in 0..<layer.frameCount {
                    try copyLayeredAsset(named: "\(prefix)-\(index).png", from: source, to: assets)
                }
            }
        }
    }

    private static func copyLayeredAsset(named name: String, from source: URL, to assets: URL) throws {
        let sourceURL = source.appendingPathComponent(name)
        guard fm.fileExists(atPath: sourceURL.path) else {
            throw TendiesBuilderError.invalidPackage("\(name) is missing from the project.")
        }
        let destination = assets.appendingPathComponent(name)
        if !fm.fileExists(atPath: destination.path) {
            try fm.copyItem(at: sourceURL, to: destination)
        }
    }

    private static func layeredDocument(
        view: FBLayerView,
        layers: [FBLayer],
        background: FBColor
    ) -> String {
        let sublayers = layers.map { layeredLayerXML($0) }.joined(separator: "\n")
        let backgroundColor: String
        if view == .background {
            backgroundColor = """
                    <backgroundColor value="\(background.camlValue)" opacity="\(num(background.alpha))"/>
            """
        } else {
            backgroundColor = ""
        }

        return """
        <?xml version="1.0" encoding="UTF-8"?>
        <caml xmlns="http://www.apple.com/CoreAnimation/1.0">
          <CALayer id="#1" allowsEdgeAntialiasing="1" allowsGroupOpacity="1" bounds="0 0 390 844" contentsFormat="RGBA8" cornerCurve="circular" geometryFlipped="0" hidden="0" name="Root Layer" position="195 422" speed="1">
        \(backgroundColor)
            <sublayers>
        \(sublayers)
            </sublayers>
        \(layeredStateBlocks(for: layers))
          </CALayer>
        </caml>
        """
    }

    private static func layeredLayerXML(_ layer: FBLayer) -> String {
        let id = layeredNodeID(layer)
        let radius = layer.effectiveCornerRadius
        var attributes = [
            "id=\"\(id)\"",
            "name=\"\(xmlEscaped(layer.name))\"",
            "bounds=\"0 0 \(num(layer.width)) \(num(layer.height))\"",
            "position=\"\(num(layer.centerX)) \(num(layer.centerY))\"",
            "opacity=\"\(num(layer.opacity))\"",
            "hidden=\"0\"",
            "allowsEdgeAntialiasing=\"1\"",
            "allowsGroupOpacity=\"1\"",
            "contentsFormat=\"RGBA8\"",
            "cornerCurve=\"circular\""
        ]
        if radius > 0 {
            attributes.append("cornerRadius=\"\(num(radius))\"")
            attributes.append("masksToBounds=\"1\"")
        }
        if layer.borderWidth > 0 {
            attributes.append("borderWidth=\"\(num(layer.borderWidth))\"")
        }
        if layer.rotation != 0 {
            attributes.append("transform.rotation.z=\"\(num(layer.rotation * .pi / 180))\"")
            attributes.append("transform=\"rotate(\(num(layer.rotation))deg)\"")
        }

        var body: String
        switch layer.kind {
        case .shape:
            body = "<backgroundColor value=\"\(layer.fill.camlValue)\" opacity=\"\(num(layer.fill.alpha))\"/>"
        case .photo:
            if let asset = layer.assetName {
                body = """
                <contents>
                  <CGImage src="assets/\(xmlEscaped(asset))"/>
                </contents>
                """
            } else {
                body = ""
            }
        case .gif:
            if let prefix = layer.assetName, layer.frameCount > 0 {
                let frames = (0..<layer.frameCount)
                    .map { "<CGImage src=\"assets/\(xmlEscaped(prefix))-\($0).png\"/>" }
                    .joined(separator: "\n")
                let duration = Double(layer.frameCount) / max(layer.fps, 1)
                body = """
                <contents type="CGImage" src="assets/\(xmlEscaped(prefix))-0.png"/>
                <animations>
                  <animation type="CAKeyframeAnimation" keyPath="contents" beginTime="1e-100" duration="\(num(duration))" removedOnCompletion="0" repeatCount="inf" repeatDuration="0" speed="1" timeOffset="0" autoreverses="0" calculationMode="discrete">
                    <values>
                \(frames)
                    </values>
                  </animation>
                </animations>
                """
            } else {
                body = ""
            }
        }

        if layer.borderWidth > 0 {
            body += "\n<borderColor value=\"\(layer.borderColor.camlValue)\" opacity=\"\(num(layer.borderColor.alpha))\"/>"
        }

        return """
        <CALayer \(attributes.joined(separator: " "))>
        \(body)
        </CALayer>
        """
    }

    private static func layeredStateBlocks(for layers: [FBLayer]) -> String {
        var buckets: [String: [String]] = [:]
        for state in FBLayerState.allCases {
            buckets[state.rawValue] = []
        }

        for layer in layers {
            let values = FBLayerState.allCases.map { ($0, layer.stateValues($0)) }
            let hasOpacity = values.contains { $0.1.hasOpacityOverride }
            let hasX = values.contains { $0.1.offsetX != 0 }
            let hasY = values.contains { $0.1.offsetY != 0 }
            let hasScale = values.contains { $0.1.hasScaleOverride }
            let hasRotation = values.contains { $0.1.hasRotationOverride }
            guard hasOpacity || hasX || hasY || hasScale || hasRotation else { continue }

            for (state, stateValues) in values {
                var elements: [String] = []
                if hasOpacity {
                    let value = stateValues.hidden ? 0 : (stateValues.opacity ?? layer.opacity)
                    elements.append(layeredStateValue(layer, keyPath: "opacity", type: "real", value: num(value)))
                }
                if hasX {
                    elements.append(layeredStateValue(
                        layer,
                        keyPath: "position.x",
                        type: "integer",
                        value: String(Int((layer.centerX + stateValues.offsetX).rounded()))
                    ))
                }
                if hasY {
                    elements.append(layeredStateValue(
                        layer,
                        keyPath: "position.y",
                        type: "integer",
                        value: String(Int((layer.centerY + stateValues.offsetY).rounded()))
                    ))
                }
                if hasScale {
                    elements.append(layeredStateValue(
                        layer,
                        keyPath: "transform.scale.xy",
                        type: "real",
                        value: num(stateValues.scale)
                    ))
                }
                if hasRotation {
                    let radians = (layer.rotation + stateValues.rotation) * .pi / 180
                    elements.append(layeredStateValue(
                        layer,
                        keyPath: "transform.rotation.z",
                        type: "real",
                        value: num(radians)
                    ))
                }
                buckets[state.rawValue, default: []].append(contentsOf: elements)
            }
        }

        var statesXML = "  <scriptComponents/>\n  <states>\n"
        for state in FBLayerState.allCases {
            statesXML += "    <LKState name=\"\(state.rawValue)\">\n      <elements>\n"
            for element in buckets[state.rawValue] ?? [] {
                statesXML += "        \(element)\n"
            }
            statesXML += "      </elements>\n    </LKState>\n"
        }
        statesXML += """
          </states>
          <stateTransitions>
            <LKStateTransition fromState="*" toState="Unlock"><elements/></LKStateTransition>
            <LKStateTransition fromState="Unlock" toState="*"><elements/></LKStateTransition>
            <LKStateTransition fromState="*" toState="Locked"><elements/></LKStateTransition>
            <LKStateTransition fromState="Locked" toState="*"><elements/></LKStateTransition>
            <LKStateTransition fromState="*" toState="Sleep"><elements/></LKStateTransition>
            <LKStateTransition fromState="Sleep" toState="*"><elements/></LKStateTransition>
          </stateTransitions>
        """
        return statesXML
    }

    private static func layeredStateValue(
        _ layer: FBLayer,
        keyPath: String,
        type: String,
        value: String
    ) -> String {
        "<LKStateSetValue targetId=\"\(layeredNodeID(layer))\" keyPath=\"\(keyPath)\"><value type=\"\(type)\" value=\"\(value)\"/></LKStateSetValue>"
    }

    private static func layeredNodeID(_ layer: FBLayer) -> String {
        "l" + layer.id.uuidString.replacingOccurrences(of: "-", with: "").lowercased()
    }

    private static func xmlEscaped(_ text: String) -> String {
        text
            .replacingOccurrences(of: "&", with: "&amp;")
            .replacingOccurrences(of: "\"", with: "&quot;")
            .replacingOccurrences(of: "<", with: "&lt;")
            .replacingOccurrences(of: ">", with: "&gt;")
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
