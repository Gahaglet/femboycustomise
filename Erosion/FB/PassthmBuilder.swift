//
//  PassthmBuilder.swift
//  femboycustomise
//
//  Renders the twelve Phone keypad buttons into the TelephonyUI-10 cache names
//  and packs them as a .passthm:
//
//    TelephonyUI-10/en-2-A B C--white.png
//    TelephonyUI-10/ru-2-A B C--mask.png
//    TelephonyUI-10/en-1---white.png
//    TelephonyUI-10/en-0-+--white.png
//
//  The lettered keys must keep their letters in the file name. A plain
//  `en-2---white.png` is ignored by Phone for 2–9, so both stems are written:
//
//    TelephonyUI-10/en-2---white.png
//    TelephonyUI-10/en-2-A B C--white.png
//
//  `_big` marks the @3x key set for TelephonyUI.
//

import Foundation
import UIKit

enum PassthmBuilderError: LocalizedError {
    case renderFailed(String)
    case failedToZip(String)

    var errorDescription: String? {
        switch self {
        case .renderFailed(let key):
            return "could not render key \(key)."
        case .failedToZip(let message):
            return "could not pack the theme: \(message)"
        }
    }
}

enum PassthmBuilder {
    static let keys = ["1", "2", "3", "4", "5", "6", "7", "8", "9", "*", "0", "#"]
    static let languages = ["en", "other", "ru", "uk"]

    private static let letters: [String: String] = [
        "2": "ABC", "3": "DEF", "4": "GHI", "5": "JKL",
        "6": "MNO", "7": "PQRS", "8": "TUV", "9": "WXYZ",
        "0": "+"
    ]

    /// Phone looks these exact stems up in TelephonyUI-10. The letters are part
    /// of the file name, not just the artwork, so a plain `en-2---white.png`
    /// would theme 1, * and # but leave every lettered key stock.
    private static let letteredFragments: [String: String] = [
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

    /// Older TelephonyUI builds (and some launchers) look keys up without the
    /// letter group. Write both so a theme made here keeps working after it is
    /// shared, not just when this app applies it.
    private static func fragments(for key: String) -> [String] {
        let blank = "-\(key)-"
        guard let lettered = letteredFragments[key], lettered != blank else {
            return [blank]
        }
        return [blank, lettered]
    }

    static func build(
        image: UIImage?,
        name: String,
        settings: PasscodeKeySettings
    ) throws -> URL {
        let work = URL.temporaryDirectory.appendingPathComponent("FBPasscode-\(UUID().uuidString)", isDirectory: true)
        let payload = work.appendingPathComponent("payload", isDirectory: true)
        let telephony = payload.appendingPathComponent("TelephonyUI-10", isDirectory: true)
        try FileManager.default.createDirectory(at: telephony, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: work) }

        for appearance in PasscodeAppearance.allCases {
            for (index, key) in keys.enumerated() {
                guard let data = renderKey(
                    key,
                    index: index,
                    image: image,
                    settings: settings,
                    appearance: appearance
                ).pngData() else {
                    throw PassthmBuilderError.renderFailed(key)
                }
                for language in languages {
                    for fragment in fragments(for: key) {
                        let file = telephony.appendingPathComponent(
                            "\(language)\(fragment)--\(appearance.fileSuffix).png"
                        )
                        try data.write(to: file, options: .atomic)
                    }
                }
            }
        }

        // TelephonyUI uses this marker to pick the @3x key set. AirCard and the
        // themes exported from real devices carry it, so include it even though
        // the in-app apply path does not need it.
        try Data().write(to: telephony.appendingPathComponent("_big"), options: .atomic)

        let scratch = payload.appendingPathComponent("theme.zip")
        do {
            try Compression.shared.compress(paths: [telephony], outputPath: scratch, format: .zip)
        } catch {
            throw PassthmBuilderError.failedToZip(error.localizedDescription)
        }

        let output = URL.documentsDirectory.appendingPathComponent("Generated", isDirectory: true)
        try FileManager.default.createDirIfNeeded(at: output)
        let safe = TendiesBuilder.sanitize(name)
        let destination = output.appendingPathComponent("\(safe)-\(Int.random(in: 100...999)).passthm")
        if FileManager.default.fileExists(atPath: destination.path) {
            try FileManager.default.removeItem(at: destination)
        }
        try FileManager.default.moveItem(at: scratch, to: destination)
        return destination
    }

    static func renderKey(
        _ key: String,
        index: Int,
        image: UIImage?,
        settings: PasscodeKeySettings,
        appearance: PasscodeAppearance
    ) -> UIImage {
        let canvas = CGSize(width: 300, height: 300)
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 1
        format.opaque = false

        return UIGraphicsImageRenderer(size: canvas, format: format).image { context in
            let cg = context.cgContext
            let keyRect = CGRect(x: 10, y: 10, width: 280, height: 280)
            let path = UIBezierPath(
                roundedRect: keyRect,
                cornerRadius: settings.shape == .circle ? keyRect.width / 2 : 76
            )

            cg.saveGState()
            path.addClip()

            let light = appearance == .mask
            let base = light
                ? UIColor(red: 0.93, green: 0.932, blue: 0.94, alpha: 1)
                : UIColor(red: 0.075, green: 0.078, blue: 0.086, alpha: 1)
            base.setFill()
            cg.fill(keyRect)

            if let image {
                let column = index % 3
                let row = index / 3

                if settings.fillMode == .slice {
                    let grid = CGRect(
                        x: keyRect.minX - CGFloat(column) * keyRect.width,
                        y: keyRect.minY - CGFloat(row) * keyRect.height,
                        width: keyRect.width * 3,
                        height: keyRect.height * 4
                    )
                    drawAspectFill(image, in: grid)
                } else {
                    let zoom = max(1, settings.zoom)
                    let target = CGRect(
                        x: keyRect.midX - keyRect.width * zoom / 2 + settings.offsetX * keyRect.width,
                        y: keyRect.midY - keyRect.height * zoom / 2 + settings.offsetY * keyRect.height,
                        width: keyRect.width * zoom,
                        height: keyRect.height * zoom
                    )
                    drawAspectFill(image, in: target)
                }
            } else {
                drawGradient(in: keyRect, light: light, context: cg)
            }

            let scrim = light
                ? UIColor.white.withAlphaComponent(0.56)
                : UIColor.black.withAlphaComponent(0.42)
            scrim.setFill()
            cg.fill(keyRect)
            cg.restoreGState()

            let ringColor = light
                ? UIColor.black.withAlphaComponent(0.45)
                : UIColor.white.withAlphaComponent(0.52)
            ringColor.setStroke()
            path.lineWidth = 3
            path.stroke()

            drawLabels(
                key: key,
                in: keyRect,
                light: light,
                mode: settings.labels
            )
        }
    }

    private static func drawAspectFill(_ image: UIImage, in rect: CGRect) {
        guard image.size.width > 0, image.size.height > 0 else { return }
        let scale = max(rect.width / image.size.width, rect.height / image.size.height)
        let size = CGSize(width: image.size.width * scale, height: image.size.height * scale)
        let origin = CGPoint(
            x: rect.midX - size.width / 2,
            y: rect.midY - size.height / 2
        )
        image.draw(in: CGRect(origin: origin, size: size))
    }

    private static func drawGradient(in rect: CGRect, light: Bool, context: CGContext) {
        let colors: [CGColor] = light
            ? [
                UIColor(red: 0.98, green: 0.98, blue: 0.985, alpha: 1).cgColor,
                UIColor(red: 0.80, green: 0.81, blue: 0.84, alpha: 1).cgColor
            ]
            : [
                UIColor(red: 0.17, green: 0.175, blue: 0.19, alpha: 1).cgColor,
                UIColor(red: 0.045, green: 0.047, blue: 0.052, alpha: 1).cgColor
            ]
        let space = CGColorSpaceCreateDeviceRGB()
        guard let gradient = CGGradient(colorsSpace: space, colors: colors as CFArray, locations: [0, 1]) else {
            return
        }
        context.drawLinearGradient(
            gradient,
            start: CGPoint(x: rect.minX, y: rect.minY),
            end: CGPoint(x: rect.maxX, y: rect.maxY),
            options: []
        )
    }

    private static func drawLabels(
        key: String,
        in rect: CGRect,
        light: Bool,
        mode: PasscodeLabelMode
    ) {
        guard mode != .none else { return }

        let color = light
            ? UIColor(white: 0.055, alpha: 1)
            : UIColor(white: 0.98, alpha: 1)
        let paragraph = NSMutableParagraphStyle()
        paragraph.alignment = .center

        let glyph = key == "*" ? "✱" : key
        let mainSize: CGFloat = (key == "*" || key == "#") ? 118 : 96
        let mainFont = UIFont.systemFont(ofSize: mainSize, weight: .regular)
        let mainAttributes: [NSAttributedString.Key: Any] = [
            .font: mainFont,
            .foregroundColor: color,
            .paragraphStyle: paragraph
        ]

        let mainRect = CGRect(
            x: rect.minX,
            y: rect.midY - mainSize * 0.64,
            width: rect.width,
            height: mainSize * 1.1
        )
        (glyph as NSString).draw(in: mainRect, withAttributes: mainAttributes)

        guard mode == .full, let group = letters[key], !group.isEmpty else { return }
        let subFont = UIFont.systemFont(ofSize: 20, weight: .semibold)
        let subAttributes: [NSAttributedString.Key: Any] = [
            .font: subFont,
            .foregroundColor: color.withAlphaComponent(0.84),
            .kern: 1.6,
            .paragraphStyle: paragraph
        ]
        let subRect = CGRect(
            x: rect.minX,
            y: rect.midY + 32,
            width: rect.width,
            height: 28
        )
        (group as NSString).draw(in: subRect, withAttributes: subAttributes)
    }
}
