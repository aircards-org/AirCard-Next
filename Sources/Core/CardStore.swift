// SPDX-License-Identifier: GPL-3.0-only
//
//  CardStore.swift
//  Reading, writing, cache invalidation, and backup restoration for Wallet card artwork.
//
//  Channel: hotd0g (WCLab 2.x implementation). Access /private/var/mobile/Library via
//  the `fid=<inode>` route of com.apple.FileProvider.LocalStorage. First use
//  /private/var/mobile as the anchor and run readdir at each level to obtain the inode, then have siriactionsd issue a lease.
//

import Foundation
import UIKit
import CryptoKit

enum CardStoreError: LocalizedError {
    case lease(String)
    case list(String)
    case io(String)
    case noCards

    var errorDescription: String? {
        switch self {
        case .lease(let s): return L("Could not obtain a lease: ") + s + "\n" + L("If you signed the app yourself, its Bundle ID must match your provisioning profile's App ID (or use a wildcard profile). Reinstalling via AltStore/SideStore, or pasting a sandbox token in About, also fixes this.")
        case .list(let s): return L("Could not list cards: ") + s
        case .io(let s): return L("Read/write failed: ") + s
        case .noCards: return L("No .pkpass found in the Passes directory")
        }
    }
}

final class CardStore {
    static let shared = CardStore()

    private let fm = FileManager.default
    private(set) var cardsRoot: String?
    private(set) var passesRoot: String?
    private(set) var accessMethod = "hotd0g"
    private var lastScanCards: [WalletCard] = []

    private let candidates = [
        "/private/var/mobile/Library/Passes/Cards",
        "/private/var/mobile/Library/Passes",
    ]

    private var documents: URL {
        fm.urls(for: .documentDirectory, in: .userDomainMask)[0]
    }
    private var legacyBaseDirectory: URL {
        documents.appendingPathComponent("CardFace", isDirectory: true)
    }
    private var baseDirectory: URL {
        if let root = cardsRoot {
            return URL(fileURLWithPath: root, isDirectory: true)
                .appendingPathComponent(".facet-backups", isDirectory: true)
        }
        return legacyBaseDirectory
    }
    private var backupsDirectory: URL {
        baseDirectory.appendingPathComponent("Backups", isDirectory: true)
    }
    private var indexURL: URL {
        baseDirectory.appendingPathComponent("applied.json")
    }

    private func migrateLegacyBackupsIfNeeded(to root: String) {
        let destBase = URL(fileURLWithPath: root, isDirectory: true)
            .appendingPathComponent(".facet-backups", isDirectory: true)
        let destBackups = destBase.appendingPathComponent("Backups", isDirectory: true)
        let legacyBackups = legacyBaseDirectory.appendingPathComponent("Backups", isDirectory: true)
        if fm.fileExists(atPath: legacyBackups.path),
           let items = try? fm.contentsOfDirectory(at: legacyBackups, includingPropertiesForKeys: nil),
           !items.isEmpty {
            try? Hotd0g.ensureDirectory(destBackups.path)
            for item in items {
                let target = destBackups.appendingPathComponent(item.lastPathComponent, isDirectory: true)
                if !fm.fileExists(atPath: target.path) {
                    try? fm.copyItem(at: item, to: target)
                }
            }
            try? fm.removeItem(at: legacyBackups)
        }
        let legacyIndex = legacyBaseDirectory.appendingPathComponent("applied.json")
        let destIndex = destBase.appendingPathComponent("applied.json")
        if fm.fileExists(atPath: legacyIndex.path) && !fm.fileExists(atPath: destIndex.path) {
            try? Hotd0g.ensureDirectory(destBase.path)
            try? fm.copyItem(at: legacyIndex, to: destIndex)
            try? fm.removeItem(at: legacyIndex)
        }
    }

    // MARK: - Leases

    @discardableResult
    func acquire() throws -> String {
        if let root = cardsRoot, fm.fileExists(atPath: root) {
            return root
        }
        var failures: [String] = []
        for candidate in candidates {
            do {
                // Same AirBeep shim the other tools use: one clean XPC client.
                try Hotd0g.grant(candidate)
            } catch {
                failures.append("\(candidate): \(error.localizedDescription)")
                continue
            }
            var root = candidate
            if candidate.hasSuffix("/Passes"),
               fm.fileExists(atPath: candidate + "/Cards") {
                root = candidate + "/Cards"
            }
            var isDir: ObjCBool = false
            guard fm.fileExists(atPath: root, isDirectory: &isDir), isDir.boolValue else {
                failures.append("\(candidate): grant acquired but directory could not be opened")
                continue
            }
            cardsRoot = root
            passesRoot = (root as NSString).deletingLastPathComponent
            accessMethod = Hotd0g.lastGrantChannel?.label ?? "hotd0g"
            migrateLegacyBackupsIfNeeded(to: root)
            FacetLog.shared.append("[wallet] grant \(root) via \(accessMethod)")
            return root
        }
        FacetLog.shared.append("[wallet] lease failed: " + failures.joined(separator: " | "))
        throw CardStoreError.lease(failures.joined(separator: " | "))
    }

    // MARK: - Scanning

    func scan() throws -> [WalletCard] {
        let root = try acquire()
        let names: [String]
        do {
            names = try fm.contentsOfDirectory(atPath: root)
        } catch {
            throw CardStoreError.list(error.localizedDescription)
        }
        let applied = loadAppliedIndex()
        var cards: [WalletCard] = []
        for name in names.sorted() where name.hasSuffix(".pkpass") {
            let id = String(name.dropLast(".pkpass".count))
            let dir = root + "/" + name
            let meta = readPassJSON(dir)
            let art = readArtwork(dir: dir, root: root, id: id)
            // Cache images are thumbnails only: never hashed as the
            // card artwork and never part of backup/restore.
            let hash = art.source == .original ? Self.digest(art.data ?? Data()) : "-"
            cards.append(WalletCard(
                id: id,
                directory: dir,
                organization: meta.organization,
                title: meta.title,
                network: meta.network,
                passType: meta.passType,
                kind: meta.kind,
                last4: meta.last4,
                artworkSource: art.source,
                thumbnailPNG: art.thumbnail,
                appliedAt: applied[id].map { Date(timeIntervalSince1970: $0) },
                artworkHash: hash
            ))
        }
        if cards.isEmpty { throw CardStoreError.noCards }
        // Payment/transit first so single-card auto-select and the
        // list head are real cards, not tickets or keys.
        cards.sort { ($0.kind.isPrimary ? 0 : 1, $0.displayName) < ($1.kind.isPrimary ? 0 : 1, $1.displayName) }
        lastScanCards = cards
        FacetLog.shared.append("[wallet] scan: \(cards.count) pass(es) in \(root)")
        for card in cards {
            FacetLog.shared.append("[wallet] \(card.displayName) · \(card.id.prefix(10)) · art=\(card.artworkHash.prefix(10))")
        }
        return cards
    }

    // MARK: - Writing Card Artwork

    struct ApplyResult {
        let written: Int
        let artworkHash: String
        let backupID: String?
    }

    func apply(pngData: Data, to card: WalletCard, log: @escaping (String) -> Void) throws -> ApplyResult {
        let root = try acquire()
        let passDir = root + "/" + card.id + ".pkpass"
        guard fm.fileExists(atPath: passDir) else {
            throw CardStoreError.io(String(format: L("%@ does not exist"), passDir))
        }
        guard let image = UIImage(data: pngData) else {
            throw CardStoreError.io(L("Image decoding failed"))
        }

        let plan = Self.artPlan(in: passDir, image: image, fileManager: fm)
        guard !plan.isEmpty else {
            throw CardStoreError.io(L("This card only has an icon/logo; there is no replaceable card artwork file"))
        }
        var skins: [String: Data] = [:]
        for item in plan { skins[item.name] = item.data }
        FacetLog.shared.append("[wallet] apply → \(card.displayName)")
        log(String(format: L("Generated %d artwork files from existing card files: %@"), skins.count, skins.keys.sorted().joined(separator: ", ")))

        let stamp = Self.stamp()
        let backupID = "\(card.id)-\(stamp)-\(UUID().uuidString)"
        let backupDir = backupsDirectory.appendingPathComponent(backupID, isDirectory: true)
        var entries: [BackupManifest.Entry] = []
        var published = false
        // The original card remains unchanged until the manifest is published, so only clean up this incomplete backup. Once published, keep it even if writing fails.
        defer {
            if !published {
                try? fm.removeItem(at: backupDir)
            }
        }

        // 1. Back up files that will be overwritten
        try fm.createDirectory(at: backupDir.appendingPathComponent("files"),
                               withIntermediateDirectories: true)
        for (name, _) in skins.sorted(by: { $0.key < $1.key }) {
            let target = passDir + "/" + name
            let existed = fm.fileExists(atPath: target)
            if existed {
                let stored = "skin__" + name
                do {
                    try fm.copyItem(atPath: target,
                                    toPath: backupDir.appendingPathComponent("files/" + stored).path)
                } catch {
                    throw CardStoreError.io(String(format: L("Backing up %@ failed: %@"), name, error.localizedDescription))
                }
            }
            entries.append(.init(kind: "skin", target: name, existed: existed, storage: existed ? "skin__" + name : nil))
        }

        // Back up the cache first and only allow artwork changes after the manifest is written to disk, ensuring the backup appears in the list even if the operation fails midway.
        var cacheTargets: [URL] = []
        for ext in [".cache", ".pkcache"] {
            let cacheDir = root + "/" + card.id + ext
            var isDir: ObjCBool = false
            guard fm.fileExists(atPath: cacheDir, isDirectory: &isDir), isDir.boolValue else { continue }
            for leaf in ["FrontFace", "Preview", "PlaceHolder"] {
                let target = cacheDir + "/" + leaf
                let existed = fm.fileExists(atPath: target)
                if existed {
                    let url = URL(fileURLWithPath: target)
                    guard try url.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile == true else {
                        throw CardStoreError.io(String(format: L("Cache is not a regular file: %@"), leaf))
                    }
                    let stored = "cache__\(ext)__\(leaf)"
                    try fm.copyItem(atPath: target,
                                    toPath: backupDir.appendingPathComponent("files/" + stored).path)
                }
                entries.append(.init(kind: "cache", target: "\(ext)|\(leaf)", existed: existed,
                                     storage: existed ? "cache__\(ext)__\(leaf)" : nil))
                cacheTargets.append(URL(fileURLWithPath: target))
            }
        }
        let manifest = BackupManifest(id: backupID, cardID: card.id, cardName: card.displayName,
                                      createdAt: Date().timeIntervalSince1970, direction: "flash",
                                      entries: entries)
        let manifestData = try JSONEncoder().encode(manifest)
        try manifestData.write(to: backupDir.appendingPathComponent("manifest.json"), options: .atomic)
        published = true

        // 2. Write the skin
        var written = 0
        for (name, data) in skins.sorted(by: { $0.key < $1.key }) {
            let target = passDir + "/" + name
            do {
                try Hotd0g.writeVerified(target, data, creating: true)
                written += 1
            } catch {
                throw CardStoreError.io(String(format: L("Writing %@ failed: %@"), name, error.localizedDescription))
            }
        }
        log(String(format: L("Wrote %d artwork files"), written))

        // 3. Invalidate the cache
        let corrupted = Data("corrupted".utf8)
        for target in cacheTargets {
            try corrupted.write(to: target)
        }

        // 4. Read back and verify
        var verified = 0
        for (name, expected) in skins {
            let actual = try Data(contentsOf: URL(fileURLWithPath: passDir + "/" + name))
            guard actual == expected else {
                throw CardStoreError.io(String(format: L("Read-back content of %@ does not match"), name))
            }
            verified += 1
        }
        let primary = skins["cardBackgroundCombined@3x.png"]
            ?? skins["cardBackgroundCombined@2x.png"]
            ?? skins["cardBackgroundCombined.pdf"]
            ?? skins.first?.value ?? Data()
        let hash = Self.digest(primary)
        log(String(format: L("Verified %d/%d files, sha256=%@…"), verified, skins.count, String(hash.prefix(12))))

        // 5. Update the index only after all card artwork passes verification.
        var index = loadAppliedIndex()
        index[card.id] = Date().timeIntervalSince1970
        saveAppliedIndex(index)
        pruneBackups(cardID: card.id, keep: 8)

        return ApplyResult(written: written, artworkHash: hash, backupID: backupID)
    }

    // MARK: - Backups

    func backups() -> [BackupEntry] {
        _ = try? acquire()
        let basePath = backupsDirectory.path
        let names = Hotd0g.listDirectory(basePath)
        guard !names.isEmpty else {
            return []
        }
        var out: [BackupEntry] = []
        for name in names {
            let manifestPath = basePath + "/" + name + "/manifest.json"
            guard let data = (try? Hotd0g.readOptional(manifestPath)) ?? nil,
                  let manifest = try? JSONDecoder().decode(BackupManifest.self, from: data) else { continue }
            // Thumbnail: the backed-up artwork itself (prefer the combined
            // background, smallest first to keep the list light).
            let thumbNames = ["cardBackgroundCombined@2x.png", "cardBackgroundCombined.png",
                              "cardBackgroundCombined@3x.png", "background@2x.png",
                              "background.png", "background@3x.png"]
            var thumb: Data? = nil
            for want in thumbNames where thumb == nil {
                if let e = manifest.entries.first(where: { $0.kind == "skin" && $0.existed && $0.target == want }),
                   let storage = e.storage {
                    if let raw = (try? Hotd0g.readOptional(basePath + "/" + name + "/files/" + storage)) ?? nil {
                        thumb = Self.downsampledThumbnail(raw)
                    }
                }
            }
            out.append(BackupEntry(id: manifest.id,
                                   cardID: manifest.cardID,
                                   cardName: manifest.cardName,
                                   createdAt: Date(timeIntervalSince1970: manifest.createdAt),
                                   fileCount: manifest.entries.filter { $0.existed }.count,
                                   direction: manifest.direction,
                                   thumbnailData: thumb))
        }
        return out.sorted { $0.createdAt > $1.createdAt }
    }

    /// Card artwork is ~1500px wide; the backup list shows it at 48x30pt.
    /// Keep only a small JPEG so a long backup list stays light in memory
    /// and row rendering never decodes a full-size PNG.
    private static func downsampledThumbnail(_ data: Data) -> Data? {
        guard let image = UIImage(data: data) else { return nil }
        let maxSide: CGFloat = 192
        let scale = min(1, maxSide / max(image.size.width, image.size.height))
        guard scale < 1 else { return data }
        let size = CGSize(width: image.size.width * scale, height: image.size.height * scale)
        let renderer = UIGraphicsImageRenderer(size: size)
        let small = renderer.image { _ in image.draw(in: CGRect(origin: .zero, size: size)) }
        return small.jpegData(compressionQuality: 0.8)
    }

    @discardableResult
    func restore(backupID: String, log: @escaping (String) -> Void) throws -> Int {
        let root = try acquire()
        let dir = backupsDirectory.appendingPathComponent(backupID, isDirectory: true)
        let manifestURL = dir.appendingPathComponent("manifest.json")
        guard let data = try? Data(contentsOf: manifestURL),
              let manifest = try? JSONDecoder().decode(BackupManifest.self, from: data) else {
            throw CardStoreError.io(L("Could not read the backup manifest"))
        }
        let passDir = root + "/" + manifest.cardID + ".pkpass"
        guard fm.fileExists(atPath: passDir) else {
            throw CardStoreError.io(String(format: L("%@ no longer exists"), passDir))
        }
        // Read all originals before modifying any card artwork. Older versions may have left only the manifest without cache copies.
        var operations: [(target: URL, original: Data?)] = []
        guard manifest.id == backupID, !manifest.cardID.contains("/"),
              manifest.entries.contains(where: { $0.kind == "skin" }) else {
            throw CardStoreError.io(L("Backup manifest is invalid"))
        }
        for entry in manifest.entries {
            let target: URL
            if entry.kind == "skin", !entry.target.contains("/"), Self.artKind(for: entry.target) != nil {
                target = URL(fileURLWithPath: passDir).appendingPathComponent(entry.target)
            } else if entry.kind == "cache" {
                let parts = entry.target.components(separatedBy: "|")
                guard parts.count == 2, [".cache", ".pkcache"].contains(parts[0]),
                      ["FrontFace", "Preview", "PlaceHolder"].contains(parts[1]) else {
                    throw CardStoreError.io(L("Cache backup manifest is invalid"))
                }
                let cacheDir = root + "/" + manifest.cardID + parts[0]
                // The system may have cleared the entire cache directory, in which case there is no need to rebuild the cache.
                guard fm.fileExists(atPath: cacheDir) else {
                    continue
                }
                target = URL(fileURLWithPath: cacheDir).appendingPathComponent(parts[1])
            } else {
                throw CardStoreError.io(L("Unrecognized backup item"))
            }
            if fm.fileExists(atPath: target.path) {
                guard try target.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile == true else {
                    throw CardStoreError.io(L("Restore target is not a regular file"))
                }
            }
            if entry.existed {
                guard let storage = entry.storage, !storage.contains("/") else {
                    throw CardStoreError.io(L("Missing backup file name"))
                }
                let source = dir.appendingPathComponent("files/" + storage)
                let original = try StoredFile.readIfPresent(source)
                if entry.kind == "cache", original == nil {
                    log(String(format: L("Old backup has no cache for %@; keeping the existing cache"), entry.target))
                    continue
                }
                guard let original, entry.kind != "skin" || !original.isEmpty else {
                    throw CardStoreError.io(String(format: L("Missing a valid artwork backup: %@"), entry.target))
                }
                operations.append((target, original))
            } else {
                operations.append((target, nil))
            }
        }

        var restored = 0
        for (target, original) in operations {
            if let original {
                // writeVerified readback-verifies and rolls back on failure.
                try Hotd0g.writeVerified(target.path, original, creating: true)
                restored += 1
            } else if fm.fileExists(atPath: target.path) {
                try fm.removeItem(at: target)
            }
        }
        log(String(format: L("Restored %d files"), restored))
        var index = loadAppliedIndex()
        index.removeValue(forKey: manifest.cardID)
        saveAppliedIndex(index)
        return restored
    }

    func deleteBackup(backupID: String) {
        _ = try? acquire()
        Hotd0g.removeDirectoryRecursive(backupsDirectory.appendingPathComponent(backupID, isDirectory: true).path)
    }

    // MARK: - Diagnostics

    func diagnostics() -> String {
        var lines: [String] = ["signing: " + Hotd0g.signingSummary()]
        lines.append("connect: " + (Hotd0g.connect() ? "ok" : "failed"))
        lines.append("accessMethod: \(accessMethod)")
        lines.append("route: \(Hotd0g.route.label)")
        lines.append("worseQuery: \(Hotd0g.worseQueryAvailable ? "available" : "unavailable") (appGroup: \(Hotd0g.appGroup ?? "none"))")
        lines.append("lastChannel: \(Hotd0g.lastGrantChannel?.label ?? "-")")
        let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "-"
        let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "-"
        lines.append("app: \(version) (\(build))")
        lines.append("iOS: \(UIDevice.current.systemVersion)")
        lines.append("cardsRoot: \(cardsRoot ?? "-")")
        // Desensitized scan summary: kind/source counts only, never
        // card numbers, pass ids, or names.
        if lastScanCards.isEmpty {
            lines.append("scan: not run yet")
        } else {
            func count(_ match: (WalletCard) -> Bool) -> Int { lastScanCards.filter(match).count }
            lines.append("scan: \(lastScanCards.count) pass(es), payment \(count { $0.kind == .payment }), transit \(count { $0.kind == .transit }), other \(count { $0.kind == .other })")
            lines.append("artwork: original \(count { $0.artworkSource == .original }), walletCache \(count { $0.artworkSource == .cache }), none \(count { $0.artworkSource == .none })")
            lines.append("withLast4: \(count { !$0.last4.isEmpty })")
        }
        for path in candidates {
            do { try Hotd0g.grant(path); lines.append("grant(\(path)) = ok") }
            catch { lines.append("grant(\(path)) = \(error.localizedDescription)") }
        }
        return lines.joined(separator: "\n")
    }

    // MARK: - Utilities

    private func readPassJSON(_ dir: String) -> PassMetadata {
        guard let data = fm.contents(atPath: dir + "/pass.json"),
              let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return PassMetadata()
        }
        return PassMetadata.parse(obj)
    }

    private struct SkinFile {
        let name: String
        let data: Data
    }

    private enum ArtKind {
        case png(CGSize)
        case pdf
    }

    private static func artKind(for name: String) -> ArtKind? {
        let lower = name.lowercased()
        guard lower.hasSuffix(".png") || lower.hasSuffix(".pdf") else { return nil }
        let stems = ["cardbackgroundcombined", "background", "diffuse", "strip"]
        guard stems.contains(where: { lower.hasPrefix($0) }) else { return nil }
        if lower.hasSuffix(".pdf") { return .pdf }
        if lower.contains("@3x") { return .png(CGSize(width: 1536, height: 969)) }
        if lower.contains("@2x") { return .png(CGSize(width: 1024, height: 646)) }
        return .png(CGSize(width: 512, height: 323))
    }

    /// Generate only the artwork files actually present on the card to avoid adding useless PNGs to PDF-only Octopus cards.
    private static func artPlan(in dir: String, image: UIImage, fileManager fm: FileManager) -> [SkinFile] {
        let names = (try? fm.contentsOfDirectory(atPath: dir)) ?? []
        var out: [SkinFile] = []
        for name in names.sorted() {
            guard let kind = artKind(for: name) else { continue }
            switch kind {
            case .png(let size):
                if let data = Skins.png(from: image, size: size) {
                    out.append(SkinFile(name: name, data: data))
                }
            case .pdf:
                out.append(SkinFile(name: name, data: Skins.pdf(from: image)))
            }
        }
        return out
    }

    private static let artNames = [
        "cardBackgroundCombined@3x.png",
        "cardBackgroundCombined@2x.png",
        "cardBackgroundCombined.png",
        "cardBackgroundCombined.pdf",
        "strip@3x.png",
        "strip@2x.png",
        "strip.png",
        "strip.pdf",
        "background@3x.png",
        "background@2x.png",
        "background.png",
        "background.pdf",
        "diffuse@3x.png",
        "diffuse@2x.png",
        "diffuse.png",
    ]

    struct ArtworkResult {
        var data: Data?
        var thumbnail: Data?
        var source: ArtworkSource = .none
    }

    /// Multi-level artwork lookup for the list/detail thumbnail:
    /// 1. known artwork files in the pass directory,
    /// 2. personalized variants present in the directory,
    /// 3. Wallet-rendered FrontFace/Preview cache (thumbnail only,
    ///    labeled in the UI, never hashed or backed up/restored).
    /// A candidate that does not decode falls through to the next.
    private func readArtwork(dir: String, root: String, id: String) -> ArtworkResult {
        var candidates: [(path: String, source: ArtworkSource)] =
            Self.artNames.map { (dir + "/" + $0, .original) }
        let names = (try? fm.contentsOfDirectory(atPath: dir)) ?? []
        let personalized = names
            .filter { name in
                let lower = name.lowercased()
                return lower.contains("personalized")
                    && (lower.hasSuffix(".png") || lower.hasSuffix(".pdf"))
            }
            .sorted()
        candidates += personalized.map { (dir + "/" + $0, .original) }
        for ext in [".cache", ".pkcache"] {
            for leaf in ["FrontFace", "Preview"] {
                candidates.append((root + "/" + id + ext + "/" + leaf, .cache))
            }
        }
        for candidate in candidates {
            guard let data = readRegularFile(candidate.path, maxBytes: 8 * 1024 * 1024),
                  let image = Skins.image(fromArt: data),
                  let thumb = Skins.thumbnail(fromImage: image) else { continue }
            return ArtworkResult(data: data, thumbnail: thumb, source: candidate.source)
        }
        return ArtworkResult()
    }

    private func readRegularFile(_ path: String, maxBytes: Int) -> Data? {
        let url = URL(fileURLWithPath: path)
        guard let values = try? url.resourceValues(forKeys: [.isRegularFileKey, .fileSizeKey]),
              values.isRegularFile == true,
              let size = values.fileSize, size > 0, size <= maxBytes else { return nil }
        return fm.contents(atPath: path)
    }

    private func loadAppliedIndex() -> [String: TimeInterval] {
        guard let data = try? Data(contentsOf: indexURL),
              let map = try? JSONDecoder().decode([String: TimeInterval].self, from: data) else { return [:] }
        return map
    }

    private func saveAppliedIndex(_ map: [String: TimeInterval]) {
        try? fm.createDirectory(at: baseDirectory, withIntermediateDirectories: true)
        if let data = try? JSONEncoder().encode(map) {
            try? data.write(to: indexURL)
        }
    }

    private func pruneBackups(cardID: String, keep: Int) {
        let all = backups().filter { $0.cardID == cardID }
        for entry in all.dropFirst(keep) {
            deleteBackup(backupID: entry.id)
        }
    }

    private static func digest(_ data: Data) -> String {
        SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
    }

    private static func stamp() -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyyMMdd-HHmmss"
        return f.string(from: Date())
    }
}

struct BackupManifest: Codable {
    struct Entry: Codable {
        let kind: String      // skin / cache
        let target: String
        let existed: Bool
        let storage: String?
    }
    let id: String
    let cardID: String
    let cardName: String
    let createdAt: TimeInterval
    let direction: String
    let entries: [Entry]
}
