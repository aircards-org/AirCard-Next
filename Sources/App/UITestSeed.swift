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
    /// Download -> apply flow screenshots: fake community page,
    /// fake wallet cards, fake downloaded artwork.
    static var seedDownloadFlow: Bool { has("-uiTestSeedDownloadFlow") }
    static var seedDownloading: Bool { has("-uiTestSeedDownloading") }
    static var seedDownloaded: Bool { has("-uiTestSeedDownloaded") }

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

    /// Fake wallet cards for the apply sheet card list.
    static func fakeCards() -> [WalletCard] {
        [
            WalletCard(id: "uitest-card-1", directory: "/tmp/uitest-1",
                       organization: "Aurora Bank", title: "Aurora Bank Platinum",
                       network: "Visa", passType: "paymentpass.com.apple", kind: .payment, last4: "4242", artworkSource: .original,
                       thumbnailPNG: thumbnail(hue: 0.58), appliedAt: nil,
                       artworkHash: "-"),
            WalletCard(id: "uitest-card-2", directory: "/tmp/uitest-2",
                       organization: "Metro Transit", title: "Metro Transit Card",
                       network: "", passType: "paymentpass.com.apple.cn", kind: .transit, artworkSource: .cache,
                       thumbnailPNG: thumbnail(hue: 0.08), appliedAt: nil,
                       artworkHash: "-"),
            WalletCard(id: "uitest-card-3", directory: "/tmp/uitest-3",
                       organization: "Skyline Rewards", title: "Skyline Rewards",
                       network: "Mastercard", passType: "paymentpass.com.apple", kind: .payment, last4: "1005", artworkSource: .original,
                       thumbnailPNG: thumbnail(hue: 0.78), appliedAt: nil,
                       artworkHash: "-"),
        ]
    }

    /// Generated card artwork standing in for a downloaded file.
    static func fakeDownloadedImageURL() -> URL {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("uitest-downloaded-card.png")
        let size = CGSize(width: 1536, height: 969)
        let renderer = UIGraphicsImageRenderer(size: size)
        let image = renderer.image { ctx in
            let colors = [UIColor(red: 0.10, green: 0.35, blue: 0.85, alpha: 1).cgColor,
                          UIColor(red: 0.55, green: 0.20, blue: 0.85, alpha: 1).cgColor,
                          UIColor(red: 0.95, green: 0.45, blue: 0.25, alpha: 1).cgColor]
            let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(),
                                      colors: colors as CFArray,
                                      locations: [0, 0.55, 1])!
            ctx.cgContext.drawLinearGradient(
                gradient, start: .zero,
                end: CGPoint(x: size.width, y: size.height), options: [])
            UIColor.white.withAlphaComponent(0.85).setFill()
            ("AURORA" as NSString).draw(
                at: CGPoint(x: 90, y: 80),
                withAttributes: [.font: UIFont.boldSystemFont(ofSize: 92),
                                 .foregroundColor: UIColor.white])
            UIColor.white.withAlphaComponent(0.25).setFill()
            ctx.cgContext.fillEllipse(in: CGRect(x: size.width - 520, y: -180,
                                                 width: 640, height: 640))
        }
        try? image.pngData()?.write(to: url)
        return url
    }

    /// Stand-in community page (CI runners hit a Cloudflare
    /// challenge on the real site): card detail + Download button.
    static var fakeCommunityHTML: String {
        "<!doctype html><html><head><meta name=\"viewport\" content=\"width=device-width, initial-scale=1\"><style>"
        + "body{font-family:-apple-system,sans-serif;margin:0;padding:64px 20px 20px;background:#f5f5f7;color:#111}"
        + "h1{font-size:22px}.sub{color:#888;font-size:14px}"
        + ".card{aspect-ratio:1.586;border-radius:18px;margin:18px 0;background:linear-gradient(120deg,#1a59d9,#8c33d9 55%,#f27340);color:#fff;padding:22px;box-sizing:border-box;font-weight:700;font-size:26px;letter-spacing:2px}"
        + "button{width:100%;padding:15px;border:0;border-radius:14px;background:#111;color:#fff;font-size:17px;font-weight:600}"
        + "</style></head><body><h1>Aurora Gradient</h1>"
        + "<div class=\"sub\">Card face · Free</div>"
        + "<div class=\"card\">AURORA</div><button>Download</button></body></html>"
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
