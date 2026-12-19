// SPDX-License-Identifier: GPL-3.0-only
//
//  UITestSeed.swift
//  Launch-argument seeds for CI UI tests / screenshots (see
//  .github/workflows/ui.yml). Inert in normal launches: every seed is
//  gated on an explicit -uiTest* argument that only the UI test target
//  passes. Lets CI render states a fresh simulator cannot reach
//  (update red dot, populated backup list) deterministically.
//

import Foundation
import UIKit

enum UITestSeed {
    static var isUITest: Bool { has("-uiTest") }
    static var seedUpdate: Bool { has("-uiTestSeedUpdate") }
    static var seedBackups: Bool { has("-uiTestSeedBackups") }

    private static func has(_ flag: String) -> Bool {
        ProcessInfo.processInfo.arguments.contains(flag)
    }

    /// Fake backup rows with generated artwork thumbnails.
    static func fakeBackups() -> [BackupEntry] {
        let now = Date()
        return [
            BackupEntry(id: "uitest-1", cardID: "card-1", cardName: "Aurora Bank",
                        createdAt: now.addingTimeInterval(-3600), fileCount: 3,
                        direction: "flash", thumbnailData: thumbnail(hue: 0.58)),
            BackupEntry(id: "uitest-2", cardID: "card-2", cardName: "Metro Transit",
                        createdAt: now.addingTimeInterval(-86400), fileCount: 3,
                        direction: "flash", thumbnailData: thumbnail(hue: 0.08)),
            BackupEntry(id: "uitest-3", cardID: "card-3", cardName: "Skyline Rewards",
                        createdAt: now.addingTimeInterval(-172800), fileCount: 2,
                        direction: "restore", thumbnailData: thumbnail(hue: 0.78)),
        ]
    }

    private static func thumbnail(hue: CGFloat) -> Data? {
        let size = CGSize(width: 192, height: 120)
        let renderer = UIGraphicsImageRenderer(size: size)
        let image = renderer.image { ctx in
            UIColor(hue: hue, saturation: 0.75, brightness: 0.85, alpha: 1).setFill()
            ctx.fill(CGRect(origin: .zero, size: size))
            UIColor(hue: hue, saturation: 0.9, brightness: 0.55, alpha: 1).setFill()
            ctx.fill(CGRect(x: 0, y: size.height * 0.62, width: size.width, height: size.height * 0.38))
        }
        return image.pngData()
    }
}
