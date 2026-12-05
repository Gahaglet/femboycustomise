//
//  FBPacks.swift
//  femboycustomise
//
//  The little starter pack that ships inside the app.
//

import Foundation

struct FBPack: Identifiable, Hashable {
    var id: String { fileName }
    var title: String
    var subtitle: String
    var fileName: String
    var fileExtension: String
    var symbol: String
}

enum FBPacks {
    static let wallpapers: [FBPack] = [
        FBPack(
            title: "ascii glow",
            subtitle: "the mascot, but make it a lock screen",
            fileName: "ascii_glow",
            fileExtension: "tendies",
            symbol: "sparkles"
        ),
        FBPack(
            title: "heartbeat",
            subtitle: "pink gradient, big heart, zero subtlety",
            fileName: "heartbeat",
            fileExtension: "tendies",
            symbol: "heart.fill"
        )
    ]

    static let dialers: [FBPack] = [
        FBPack(
            title: "heartbeat dialer",
            subtitle: "pink keys for the Phone app",
            fileName: "heartbeat_dialer",
            fileExtension: "passthm",
            symbol: "circle.grid.3x3.fill"
        )
    ]

    static func url(for pack: FBPack) -> URL? {
        Bundle.main.url(forResource: pack.fileName, withExtension: pack.fileExtension)
    }
}
