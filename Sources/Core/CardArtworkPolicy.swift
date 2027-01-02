// SPDX-License-Identifier: GPL-3.0-only
//
//  CardArtworkPolicy.swift
//  Pure-Foundation artwork eligibility and backup-manifest policy, so
//  the write plan, the preview lookup and restore validation share
//  one definition and are unit-tested without a device.
//

import Foundation

/// Which files inside a .pkpass directory are replaceable card
/// artwork. The write plan generates exactly these; the preview
/// lookup labels only these as original artwork.
enum ArtworkPolicy {
    enum Kind: Equatable {
        case png(width: Int, height: Int)
        case pdf
    }

    static func kind(for name: String) -> Kind? {
        let lower = name.lowercased()
        guard !lower.contains("/"),
              lower.hasSuffix(".png") || lower.hasSuffix(".pdf") else { return nil }
        let stems = ["cardbackgroundcombined", "background", "diffuse", "strip"]
        guard stems.contains(where: { lower.hasPrefix($0) }) else { return nil }
        if lower.hasSuffix(".pdf") { return .pdf }
        if lower.contains("@3x") { return .png(width: 1536, height: 969) }
        if lower.contains("@2x") { return .png(width: 1024, height: 646) }
        return .png(width: 512, height: 323)
    }

    static func isWritableArtwork(_ name: String) -> Bool { kind(for: name) != nil }

    /// Preview candidates inside the pass directory, best first.
    /// Includes diffuse.pdf, which the write plan can replace.
    static let previewNames = [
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
        "diffuse.pdf",
    ]

    /// Personalized variants count as original artwork only when the
    /// write plan can actually replace them.
    static func isPersonalizedArtwork(_ name: String) -> Bool {
        name.lowercased().contains("personalized") && isWritableArtwork(name)
    }

    /// An original is restorable only when restore would accept its
    /// backup: a regular file, and for artwork never zero bytes
    /// (restore rejects an empty artwork backup as invalid, so
    /// writing over a zero-byte original would strand the card).
    static func isRestorableOriginal(kind: String, isRegularFile: Bool, size: Int) -> Bool {
        guard isRegularFile else { return false }
        if kind == "skin" { return size > 0 }
        return true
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

/// Manifest validation shared by restore and the backup list. Every
/// entry's kind, target and storage filename must correspond exactly,
/// so a cache blob can never be restored as artwork (or the reverse)
/// through a malformed or modified manifest.
enum BackupPolicy {
    static let cacheExtensions = [".cache", ".pkcache"]
    static let cacheLeaves = ["FrontFace", "Preview", "PlaceHolder"]

    /// The one storage filename an entry may use, or nil when the
    /// kind/target pair itself is not recognized.
    static func expectedStorage(kind: String, target: String) -> String? {
        switch kind {
        case "skin":
            guard ArtworkPolicy.isWritableArtwork(target) else { return nil }
            return "skin__" + target
        case "cache":
            let parts = target.components(separatedBy: "|")
            guard parts.count == 2,
                  cacheExtensions.contains(parts[0]),
                  cacheLeaves.contains(parts[1]) else { return nil }
            return "cache__\(parts[0])__\(parts[1])"
        default:
            return nil
        }
    }

    static func isValidEntry(_ entry: BackupManifest.Entry) -> Bool {
        guard let expected = expectedStorage(kind: entry.kind, target: entry.target)
        else { return false }
        // Existed entries must name exactly the bound storage file;
        // absent entries must not name one at all.
        return entry.existed ? entry.storage == expected : entry.storage == nil
    }

    /// Whole-manifest checks that do not touch the filesystem.
    static func isValidManifest(_ manifest: BackupManifest, backupID: String) -> Bool {
        guard manifest.id == backupID,
              isSafePathComponent(manifest.cardID),
              manifest.entries.contains(where: { $0.kind == "skin" })
        else { return false }
        var seen: Set<String> = []
        for entry in manifest.entries {
            guard isValidEntry(entry) else { return false }
            let key = entry.kind + "|" + entry.target
            guard seen.insert(key).inserted else { return false }
        }
        return true
    }

    static func isSafePathComponent(_ name: String) -> Bool {
        !name.isEmpty && name != "." && name != ".." && !name.contains("/")
    }
}
