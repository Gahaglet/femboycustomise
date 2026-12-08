//
//  PosterBoardHandler.swift
//  Erosion
//
//  Created by lunginspector on 8/19/26.
//

import Foundation

struct TendiesObject: Identifiable, Codable {
    var id = UUID()
    var name: String
    var folderName: String
    var descrNames: [String]
    var isOn: Bool = false
    var targetDescr: PBPath = .wpKit
}

enum PBPath: String, Codable, CaseIterable {
    case wpKit, mercury, photos
    
    var path: String {
        switch self {
        case .wpKit: return "Library/Application Support/PRBPosterExtensionDataStore/61/Extensions/com.apple.WallpaperKit.CollectionsPoster/descriptors"
        case .mercury: return "Library/Application Support/PRBPosterExtensionDataStore/61/Extensions/com.apple.MercuryPoster/descriptors"
        case .photos: return "Library/Application Support/PRBPosterExtensionDataStore/61/Extensions/com.apple.PhotosUIPrivate.PhotosPosterProvider/descriptors"
        }
    }
}

final class PBHandler {
    func makeObjectFromTendies(at url: URL) -> TendiesObject? {
        let rawURL = URL.temporaryDirectory.appendingPathComponent("ImportedTendies_\(url.lastPathComponent)_\(UUID())")
        do {
            try Compression.shared.extract(path: url, to: rawURL)
            
            // before anything else, we need to get the urls at which the descriptors are stored. the only problem: importing this SUCKS SO MUCH BECAUSE NO ONE MADE A SPECIFIC FORMAT THAT .tendies SHOULD BE STRUCTRED IN!!!
            // this won't be fun.
            var rootURLs = try fm.contentsOfDirectory(at: rawURL, includingPropertiesForKeys: [.isDirectoryKey], options: .skipsHiddenFiles)
            var pbPath = PBPath.wpKit
            
            func getDescriptorURLs() -> [URL]? {
                var descrURLs: [URL] = []
                
                // before anything else, we'll check to see if the files are perhaps nested. sometimes this happens.
                if let urlToReadRootFrom = rootURLs.first(where: { !$0.lastPathComponent.localizedCaseInsensitiveContains("descriptor") && !$0.lastPathComponent.localizedCaseInsensitiveContains("ordered-descriptor") && !$0.lastPathComponent.localizedCaseInsensitiveContains("container") && !$0.lastPathComponent.localizedCaseInsensitiveContains("__MACOSX") }) {
                    if let newURLs = try? fm.contentsOfDirectory(at: urlToReadRootFrom, includingPropertiesForKeys: nil, options: .skipsHiddenFiles) {
                        rootURLs = newURLs
                    }
                }
                
                // check #1: if the folder is any of these thingies and just add the urls it needs. super simple!
                for dirURL in rootURLs {
                    let dirName = dirURL.lastPathComponent
                    if dirName.localizedCaseInsensitiveContains("descriptor") || dirName.localizedCaseInsensitiveContains("ordered-descriptor") || dirName.localizedCaseInsensitiveContains("video-descriptor") {
                        if dirName.localizedCaseInsensitiveContains("video-descriptor") {
                            pbPath = .photos
                        }
                        if let folderURLs = try? fm.contentsOfDirectory(at: dirURL, includingPropertiesForKeys: nil, options: .skipsHiddenFiles) {
                            if let _ = folderURLs.first(where: { $0.lastPathComponent == "VideoCAML" }) {
                                pbPath = .photos
                            }
                            for descrURL in folderURLs where isDirectory(descrURL) {
                                descrURLs.append(descrURL)
                            }
                            return descrURLs.isEmpty ? nil : descrURLs
                        }
                    }
                }
                
                // check #2: alright, so it might be nested inside of the container directory. see if it is and jump to it if so. this check also will tell us where we should write to.
                if let dirURL = rootURLs.first(where: { $0.lastPathComponent.localizedCaseInsensitiveContains("container") }) {
                    let options: [PBPath] = [.wpKit, .mercury, .photos]
                    
                    if let matched = options
                        .map({ (path: $0, url: dirURL.appendingPathComponent($0.path)) })
                        .first(where: { fm.fileExists(atPath: $0.url.path) }) {
                        pbPath = matched.path
                        if let folderURLs = try? fm.contentsOfDirectory(at: matched.url, includingPropertiesForKeys: nil, options: .skipsHiddenFiles) {
                            for descrDir in folderURLs where isDirectory(descrDir) {
                                descrURLs.append(descrDir)
                            }
                            return descrURLs.isEmpty ? nil : descrURLs
                        }
                    }
                }
                return nil
            }
            
            if let descrURLs = getDescriptorURLs() {
                let tendiesName = url.deletingPathExtension().lastPathComponent
                var tendiesObject = TendiesObject(name: tendiesName, folderName: "", descrNames: [], targetDescr: pbPath)
                tendiesObject.folderName = "ImportedTendies_\(tendiesName)_\(UUID())"
                let descrRootURL = AppURL.pbFolders.appendingPathComponent(tendiesObject.folderName)
                try fm.createDirIfNeeded(at: descrRootURL)
                for url in descrURLs {
                    let descrName = tendiesObject.targetDescr == .mercury ? url.lastPathComponent : UUID().uuidString
                    let targetURL = descrRootURL.appendingPathComponent(descrName)
                    try fm.moveItem(at: url, to: targetURL)
                    tendiesObject.descrNames.append(descrName)
                    if tendiesObject.targetDescr != .mercury {
                        randomizeWPIds(targetURL)
                    }
                }
                print("(pb) imported new .tendies successfully!\nObject: \(tendiesObject)")
                return tendiesObject
            }
        } catch {
            print("(pb) failed to extract .tendies: \(error.localizedDescription)")
        }
        return nil
    }
    
    private func isDirectory(_ url: URL) -> Bool {
        guard let values = try? url.resourceValues(forKeys: [.isDirectoryKey]) else { return false }
        return values.isDirectory == true
    }

    /// The descriptor id is the only value that has to be unique. The wallpaper
    /// package keeps the template's internal id (7400) together with its 7400.*
    /// CA folder names and suggestion metadata. Rewriting Wallpaper.plist ids
    /// while leaving those names untouched made the package inconsistent and
    /// PosterBoard rendered a black wallpaper.
    private func randomizeWPIds(_ descrURL: URL) {
        let id = Int.random(in: 9999...99999)
        let files = allFiles(in: descrURL)
        let wallpaperName = files
            .first(where: { $0.lastPathComponent == "Wallpaper.plist" })?
            .deletingLastPathComponent().lastPathComponent

        for url in files {
            switch url.lastPathComponent {
            case "com.apple.posterkit.provider.descriptor.identifier":
                try? String(id).data(using: .utf8)?.write(to: url)
            case "com.apple.posterkit.provider.contents.userInfo":
                // Merge instead of replacing the dictionary: userInfo also
                // carries posterEnvironmentOverrides.
                var values: [String: Any] = ["wallpaperRepresentingIdentifier": String(id)]
                if let wallpaperName {
                    values["wallpaperRepresentingFileName"] = wallpaperName
                }
                setPlistValuesAndWrite(url, values: values)
            default:
                continue
            }
        }

        print("(pb) randomized descriptor id to \(id) in \(descrURL.lastPathComponent)")
    }

    /// Repairs packages built by 0.2.3 - 0.3.1, where Wallpaper.plist ids were
    /// randomized but the 7400.* folder and file names were left alone. Resets
    /// the wallpaper id and every asset id to the common folder prefix.
    func repairLegacyWallpaperIdentifiers(in descrURL: URL) {
        let files = allFiles(in: descrURL)
        guard let plistURL = files.first(where: { $0.lastPathComponent == "Wallpaper.plist" }),
              let data = fm.contents(atPath: plistURL.path),
              var plist = try? PropertyListSerialization.propertyList(from: data, options: [], format: nil) as? [String: Any],
              var assets = plist["assets"] as? [String: Any] else { return }

        let prefix = wallpaperPrefix(assets: assets, plistURL: plistURL)
        guard let prefix, let preferred = Int(prefix) else { return }

        var changed = "\(plist["identifier"] ?? "")" != "\(preferred)"
        plist["identifier"] = preferred

        for (assetKey, assetValue) in assets {
            guard var variants = assetValue as? [String: Any] else { continue }
            for (variantKey, variantValue) in variants {
                guard var definition = variantValue as? [String: Any] else { continue }
                if "\(definition["identifier"] ?? "")" != "\(preferred)" {
                    changed = true
                    definition["identifier"] = preferred
                    variants[variantKey] = definition
                }
            }
            assets[assetKey] = variants
        }
        plist["assets"] = assets

        guard changed,
              let newData = try? PropertyListSerialization.data(fromPropertyList: plist, format: .binary, options: 0) else { return }
        try? newData.write(to: plistURL, options: .atomic)
        print("(pb) restored wallpaper id \(preferred) in \(descrURL.lastPathComponent)")
    }

    private func wallpaperPrefix(assets: [String: Any], plistURL: URL) -> String? {
        for (_, assetValue) in assets {
            guard let variants = assetValue as? [String: Any] else { continue }
            for (_, variantValue) in variants {
                guard let definition = variantValue as? [String: Any],
                      let name = definition["backgroundAnimationFileName"] as? String else { continue }
                return name.split(separator: ".").first.map(String.init)
            }
        }
        return plistURL.deletingLastPathComponent().lastPathComponent
            .split(separator: ".").first.map(String.init)
    }

    private func allFiles(in root: URL) -> [URL] {
        guard let subpaths = try? fm.subpathsOfDirectory(atPath: root.path) else { return [] }
        return subpaths.compactMap { relative -> URL? in
            let url = root.appendingPathComponent(relative)
            guard let values = try? url.resourceValues(forKeys: [.isRegularFileKey]),
                  values.isRegularFile == true else { return nil }
            return url
        }
    }

    private func setPlistValuesAndWrite(_ url: URL, values: [String: Any]) {
        do {
            guard let data = fm.contents(atPath: url.path),
                  var dict = try PropertyListSerialization.propertyList(from: data, options: [], format: nil) as? [String : Any] else {
                throw "failed to get plist!"
            }
            for (key, value) in values {
                dict[key] = value
            }
            guard let newData = try? PropertyListSerialization.data(fromPropertyList: dict, format: .binary, options: 0) else {
                throw "failed to serialize dict!"
            }
            try newData.write(to: url)
        } catch {
            print("(pb) failed to update plist: \(error.localizedDescription)")
        }
    }

}
