//
//  PosterBoardService.swift
//  femboycustomise
//
//  Shared PosterBoard import/apply/reset plumbing, used by the library and CA Studio.
//

import Foundation
import UIKit

final class PosterBoardService {
    static let shared = PosterBoardService()

    private init() {}

    var containerHash: String {
        UserDefaults.standard.string(forKey: "pbContainerHash") ?? ""
    }

    var containerPath: String {
        guard !containerHash.isEmpty else { return "" }
        return "/var/mobile/Containers/Data/Application/\(containerHash)"
    }

    var storedObjects: [TendiesObject] {
        guard let raw = UserDefaults.standard.string(forKey: "tendiesArray"),
              let data = raw.data(using: .utf8),
              let objects = try? JSONDecoder().decode([TendiesObject].self, from: data) else {
            return []
        }
        return objects
    }

    func saveObjects(_ objects: [TendiesObject]) {
        guard let data = try? JSONEncoder().encode(objects),
              let raw = String(data: data, encoding: .utf8) else { return }
        UserDefaults.standard.set(raw, forKey: "tendiesArray")
    }

    func addObject(_ object: TendiesObject) {
        var objects = storedObjects
        if let index = objects.firstIndex(where: { $0.id == object.id }) {
            objects[index] = object
        } else {
            objects.append(object)
        }
        saveObjects(objects)
    }

    func removeObject(id: UUID) {
        var objects = storedObjects
        guard let index = objects.firstIndex(where: { $0.id == id }) else { return }
        let folder = AppURL.pbFolders.appendingPathComponent(objects[index].folderName)
        try? fm.removeItem(at: folder)
        objects.remove(at: index)
        saveObjects(objects)
    }

    func importTendies(at url: URL) -> TendiesObject? {
        let stop = url.startAccessingSecurityScopedResource()
        defer { if stop { url.stopAccessingSecurityScopedResource() } }
        guard let object = pbHandler.makeObjectFromTendies(at: url) else { return nil }
        addObject(object)
        return object
    }

    func applyObjects(_ objects: [TendiesObject]) -> (Bool, String) {
        guard !containerPath.isEmpty else {
            return (false, "PosterBoard container hash is missing. Fetch it first.")
        }
        guard !objects.isEmpty else {
            return (false, "Select at least one wallpaper first.")
        }

        for target in Set(objects.map(\.targetDescr)) {
            let path = "\(containerPath)/\(target.path)"
            let result = wq.grantAccess(path: path)
            if !result.0 {
                print("(fb-pb) failed to grant access at \(path): \(result.2)")
                return (false, result.2)
            }
        }

        for object in objects {
            let container = URL(fileURLWithPath: "\(containerPath)/\(object.targetDescr.path)")
            for descriptor in object.descrNames {
                let source = AppURL.pbFolders
                    .appendingPathComponent(object.folderName)
                    .appendingPathComponent(descriptor)
                let target = object.targetDescr == .mercury
                    ? container.appendingPathComponent(source.lastPathComponent)
                    : container.appendingPathComponent(UUID().uuidString)
                do {
                    if object.targetDescr != .mercury {
                        // Repair old imports before copying. The stored copy is
                        // in our sandbox, so it is always writable; the applied
                        // copy inside PosterBoard may reject writes even after
                        // the container grant, which used to block apply with a
                        // false "identifiers could not be synchronized" error.
                        if !pbHandler.verifyIdentifiers(in: source) {
                            pbHandler.syncIdentifiers(in: source, id: Int.random(in: 9999...99999))
                            if !pbHandler.verifyIdentifiers(in: source) {
                                print("(fb-pb) identifier check still failing for \(source.lastPathComponent); applying the imported copy anyway")
                            }
                        }
                    }
                    try fm.copyItem(at: source, to: target)
                } catch {
                    print("(fb-pb) failed to copy descriptor: \(error.localizedDescription)")
                    return (false, error.localizedDescription)
                }
            }
        }

        return (true, "")
    }

    func setSelection(id: UUID, isOn: Bool) {
        var objects = storedObjects
        guard let index = objects.firstIndex(where: { $0.id == id }) else { return }
        objects[index].isOn = isOn
        saveObjects(objects)
    }

    func selectOnly(id: UUID) {
        var objects = storedObjects
        for index in objects.indices {
            objects[index].isOn = objects[index].id == id
        }
        saveObjects(objects)
    }

    func resetWallpapers() -> Bool {
        guard !containerPath.isEmpty else { return false }
        var ok = true
        for path in [PBPath.wpKit, .mercury, .photos] {
            let raw = "\(containerPath)/\(path.path)"
            let target = URL(fileURLWithPath: raw)
            if !fm.isWritableFile(atPath: raw) {
                _ = wq.grantAccess(path: raw)
            }
            do {
                let contents = try fm.contentsOfDirectory(at: target, includingPropertiesForKeys: nil)
                for url in contents {
                    try fm.removeItem(at: url)
                }
            } catch {
                print("(fb-pb) reset failed for \(path.rawValue): \(error.localizedDescription)")
                ok = false
            }
        }
        return ok
    }
}

final class TendiesPreviewCache {
    static let shared = TendiesPreviewCache()
    private let cache = NSCache<NSString, UIImage>()

    private init() {
        cache.countLimit = 80
    }

    func image(for object: TendiesObject) -> UIImage? {
        let key = object.folderName as NSString
        if let cached = cache.object(forKey: key) { return cached }
        let folder = AppURL.pbFolders.appendingPathComponent(object.folderName)
        guard let image = Self.bestImage(in: folder) else { return nil }
        cache.setObject(image, forKey: key)
        return image
    }

    func image(forCAFolder folder: URL) -> UIImage? {
        let key = folder.path as NSString
        if let cached = cache.object(forKey: key) { return cached }
        guard let image = Self.bestImage(in: folder) else { return nil }
        cache.setObject(image, forKey: key)
        return image
    }

    static func bestImage(in folder: URL) -> UIImage? {
        guard let enumerator = fm.enumerator(
            at: folder,
            includingPropertiesForKeys: [.isRegularFileKey, .fileSizeKey],
            options: [.skipsHiddenFiles]
        ) else { return nil }

        var best: (URL, Int)?
        for case let url as URL in enumerator {
            let ext = url.pathExtension.lowercased()
            guard ["png", "jpg", "jpeg", "heic", "webp"].contains(ext) else { continue }
            // Emitter sprites are tiny and look like a blurry card when scaled
            // up. Let the library show its gradient fallback instead.
            guard url.lastPathComponent != "particle.png" else { continue }
            let size = (try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0
            if best == nil || size > best!.1 {
                best = (url, size)
            }
        }

        guard let url = best?.0, let image = UIImage(contentsOfFile: url.path) else { return nil }
        return image
    }
}
