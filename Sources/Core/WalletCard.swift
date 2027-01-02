// SPDX-License-Identifier: GPL-3.0-only
//
//  WalletCard.swift
//  A Wallet card read from /private/var/mobile/Library/Passes/Cards.
//

import Foundation

struct WalletCard: Identifiable, Hashable {
    let id: String            // pass id / filename (without .pkpass)
    let directory: String     // Absolute path
    var organization: String
    var title: String
    var network: String
    var passType: String
    var kind: PassKind = .other
    var last4: String = ""
    var artworkSource: ArtworkSource = .none
    var thumbnailPNG: Data?
    var appliedAt: Date?      // When this app last wrote the artwork
    var artworkHash: String   // Short hash of the current @3x artwork, used to verify that the write succeeded

    var displayName: String {
        // Sanitized again here so a name can never carry a full card
        // number into the UI, the session log or a backup manifest,
        // whatever path constructed the card.
        if !title.isEmpty { return MetadataPrivacy.sanitizeDisplay(title) }
        if !organization.isEmpty { return MetadataPrivacy.sanitizeDisplay(organization) }
        return MetadataPrivacy.sanitizeDisplay(id)
    }

    var subtitle: String {
        var parts: [String] = []
        if !organization.isEmpty { parts.append(organization) }
        if !network.isEmpty { parts.append(network) }
        if !last4.isEmpty { parts.append("•••• " + last4) }
        if appliedAt != nil { parts.append(L("Custom artwork")) }
        return parts.joined(separator: " · ")
    }
}

struct BackupEntry: Identifiable, Hashable {
    let id: String            // Directory name
    let cardID: String
    let cardName: String
    let createdAt: Date
    let fileCount: Int
    let direction: String     // flash / restore
    var thumbnailData: Data? = nil   // downsampled card artwork, for the backup list icon

    // Thumbnail bytes stay out of equality/hashing: list diffing must not
    // hash image data, and a re-scan with identical metadata is not a change.
    static func == (lhs: BackupEntry, rhs: BackupEntry) -> Bool {
        lhs.id == rhs.id && lhs.cardID == rhs.cardID && lhs.cardName == rhs.cardName
            && lhs.createdAt == rhs.createdAt && lhs.fileCount == rhs.fileCount
            && lhs.direction == rhs.direction
    }
    func hash(into hasher: inout Hasher) { hasher.combine(id) }
}
