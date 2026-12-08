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
                        if !verifyIdentifiers(in: targetURL) {
                            print("(pb) imported descriptor has mismatched identifiers: \(descrName)")
                        }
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

    private func randomizeWPIds(_ descrURL: URL) {
        syncIdentifiers(in: descrURL, id: Int.random(in: 9999...99999))
    }

    /// Rewrites every identifier-bearing file in a descriptor.
    ///
    /// Do not use `FileManager.enumerator` with `.skipsPackageDescendants` here:
    /// `.wallpaper` and `.ca` are packages, so `Wallpaper.plist` inside the
    /// wallpaper package can be skipped. The descriptor id is then newer than
    /// the wallpaper id, and PosterBoard cannot pair the two, which renders an
    /// empty black wallpaper. `subpathsOfDirectory` walks package contents.
    func syncIdentifiers(in descrURL: URL, id: Int) {
        let files = allFiles(in: descrURL)
        let wallpaperName = files
            .first(where: { $0.lastPathComponent == "Wallpaper.plist" })?
            .deletingLastPathComponent().lastPathComponent

        for url in files {
            switch url.lastPathComponent {
            case "com.apple.posterkit.provider.descriptor.identifier":
                try? String(id).data(using: .utf8)?.write(to: url)
            case "com.apple.posterkit.provider.contents.userInfo":
                // Merge instead of replacing the dictionary: the template's
                // userInfo also carries posterEnvironmentOverrides, and
                // dropping unknown keys can make PosterBoard ignore the poster.
                var values: [String: Any] = ["wallpaperRepresentingIdentifier": String(id)]
                if let wallpaperName {
                    values["wallpaperRepresentingFileName"] = wallpaperName
                }
                setPlistValuesAndWrite(url, values: values)
            case "Wallpaper.plist":
                rewriteWallpaperIdentifiers(url, id: id)
            default:
                continue
            }
        }

        print("(pb) synchronized descriptor identifiers to \(id) in \(descrURL.lastPathComponent)")
    }

    /// Returns true when the descriptor id, the wallpaper id, every asset id
    /// and the userInfo id all agree.
    func verifyIdentifiers(in descrURL: URL) -> Bool {
        let files = allFiles(in: descrURL)
        guard let descriptorFile = files.first(where: { $0.lastPathComponent == "com.apple.posterkit.provider.descriptor.identifier" }),
              let descriptorID = try? String(contentsOf: descriptorFile, encoding: .utf8)
                .trimmingCharacters(in: .whitespacesAndNewlines),
              let wallpaperURL = files.first(where: { $0.lastPathComponent == "Wallpaper.plist" }),
              let data = fm.contents(atPath: wallpaperURL.path),
              let plist = try? PropertyListSerialization.propertyList(from: data, options: [], format: nil) as? [String: Any],
              let wallpaperID = plist["identifier"] else {
            print("(pb) identifier check failed: descriptor or wallpaper plist is missing")
            return false
        }

        var assetIDs: [String] = []
        if let assets = plist["assets"] as? [String: Any] {
            for (_, assetValue) in assets {
                guard let variants = assetValue as? [String: Any] else { continue }
                for (_, variantValue) in variants {
                    guard let definition = variantValue as? [String: Any],
                          let assetID = definition["identifier"] else { continue }
                    assetIDs.append("\(assetID)")
                }
            }
        }

        let wallpaperMatches = "\(wallpaperID)" == descriptorID
        let assetsMatch = assetIDs.allSatisfy { $0 == descriptorID }
        let userInfoMatches: Bool
        if let userInfoURL = files.first(where: { $0.lastPathComponent == "com.apple.posterkit.provider.contents.userInfo" }),
           let infoData = fm.contents(atPath: userInfoURL.path),
           let info = try? PropertyListSerialization.propertyList(from: infoData, options: [], format: nil) as? [String: Any],
           let infoID = info["wallpaperRepresentingIdentifier"] {
            userInfoMatches = "\(infoID)" == descriptorID
        } else {
            userInfoMatches = true
        }

        if !(wallpaperMatches && assetsMatch && userInfoMatches) {
            print("(pb) identifier mismatch: descriptor \(descriptorID), wallpaper \(wallpaperID), assets \(assetIDs), userInfo \(userInfoMatches)")
        }
        return wallpaperMatches && assetsMatch && userInfoMatches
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

    /// The top-level wallpaper identifier must match the identifier stored on
    /// the asset entry, otherwise PosterBoard cannot pair the descriptor with
    /// its wallpaper contents and renders an empty (black) screen.
    private func rewriteWallpaperIdentifiers(_ url: URL, id: Int) {
        do {
            guard let data = fm.contents(atPath: url.path),
                  var dict = try PropertyListSerialization.propertyList(from: data, options: [], format: nil) as? [String: Any] else {
                throw "failed to get plist!"
            }
            dict["identifier"] = id
            if var assets = dict["assets"] as? [String: Any] {
                for (assetKey, assetValue) in assets {
                    guard var variants = assetValue as? [String: Any] else { continue }
                    for (variantKey, variantValue) in variants {
                        guard var definition = variantValue as? [String: Any] else { continue }
                        definition["identifier"] = id
                        variants[variantKey] = definition
                    }
                    assets[assetKey] = variants
                }
                dict["assets"] = assets
            }
            let newData = try PropertyListSerialization.data(fromPropertyList: dict, format: .binary, options: 0)
            try newData.write(to: url)
        } catch {
            print("(pb) failed to update wallpaper identifiers: \(error.localizedDescription)")
        }
    }
}
