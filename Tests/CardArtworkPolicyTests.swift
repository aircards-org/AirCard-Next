// SPDX-License-Identifier: GPL-3.0-only

import Foundation
import XCTest

final class CardArtworkPolicyTests: XCTestCase {
    // MARK: - Artwork eligibility

    func testDiffusePDFIsPreviewableAndWritable() {
        XCTAssertTrue(ArtworkPolicy.previewNames.contains("diffuse.pdf"))
        XCTAssertTrue(ArtworkPolicy.isWritableArtwork("diffuse.pdf"))
    }

    func testPersonalizedArtworkMustBeWritable() {
        XCTAssertTrue(ArtworkPolicy.isPersonalizedArtwork("cardBackgroundCombinedPersonalized@3x.png"))
        XCTAssertFalse(ArtworkPolicy.isPersonalizedArtwork("logoPersonalized.png"))
        XCTAssertFalse(ArtworkPolicy.isPersonalizedArtwork("personalized.pdf"))
    }

    func testZeroByteOriginalIsNotRestorable() {
        XCTAssertFalse(ArtworkPolicy.isRestorableOriginal(kind: "skin", isRegularFile: true, size: 0))
        XCTAssertTrue(ArtworkPolicy.isRestorableOriginal(kind: "skin", isRegularFile: true, size: 128))
        XCTAssertFalse(ArtworkPolicy.isRestorableOriginal(kind: "skin", isRegularFile: false, size: 128))
        XCTAssertFalse(ArtworkPolicy.isRestorableOriginal(kind: "cache", isRegularFile: false, size: 128))
    }

    // MARK: - Manifest kind/target/storage binding

    private func manifest(entries: [BackupManifest.Entry]) -> BackupManifest {
        BackupManifest(id: "backup-1", cardID: "card-1", cardName: "Aurora Bank",
                       createdAt: 0, direction: "flash", entries: entries)
    }

    func testValidManifestPasses() {
        let m = manifest(entries: [
            .init(kind: "skin", target: "strip.png", existed: true, storage: "skin__strip.png"),
            .init(kind: "skin", target: "background.png", existed: false, storage: nil),
            .init(kind: "cache", target: ".cache|FrontFace", existed: true,
                  storage: "cache__.cache__FrontFace"),
        ])
        XCTAssertTrue(BackupPolicy.isValidManifest(m, backupID: "backup-1"))
    }

    func testCacheBlobCannotPoseAsArtwork() {
        let m = manifest(entries: [
            .init(kind: "skin", target: "strip.png", existed: true,
                  storage: "cache__.cache__FrontFace"),
        ])
        XCTAssertFalse(BackupPolicy.isValidManifest(m, backupID: "backup-1"))
    }

    func testArtworkCannotPoseAsCache() {
        let m = manifest(entries: [
            .init(kind: "skin", target: "strip.png", existed: true, storage: "skin__strip.png"),
            .init(kind: "cache", target: ".pkcache|Preview", existed: true,
                  storage: "skin__strip.png"),
        ])
        XCTAssertFalse(BackupPolicy.isValidManifest(m, backupID: "backup-1"))
    }

    func testExistedStorageMismatchRejected() {
        let missing = manifest(entries: [
            .init(kind: "skin", target: "strip.png", existed: true, storage: nil),
        ])
        XCTAssertFalse(BackupPolicy.isValidManifest(missing, backupID: "backup-1"))
        let unexpected = manifest(entries: [
            .init(kind: "skin", target: "strip.png", existed: false, storage: "skin__strip.png"),
        ])
        XCTAssertFalse(BackupPolicy.isValidManifest(unexpected, backupID: "backup-1"))
    }

    func testUnknownKindTargetAndDuplicatesRejected() {
        let unknownKind = manifest(entries: [
            .init(kind: "other", target: "strip.png", existed: true, storage: "skin__strip.png"),
        ])
        XCTAssertFalse(BackupPolicy.isValidManifest(unknownKind, backupID: "backup-1"))
        let badTarget = manifest(entries: [
            .init(kind: "skin", target: "../strip.png", existed: true, storage: "skin__../strip.png"),
        ])
        XCTAssertFalse(BackupPolicy.isValidManifest(badTarget, backupID: "backup-1"))
        let duplicate = manifest(entries: [
            .init(kind: "skin", target: "strip.png", existed: true, storage: "skin__strip.png"),
            .init(kind: "skin", target: "strip.png", existed: true, storage: "skin__strip.png"),
        ])
        XCTAssertFalse(BackupPolicy.isValidManifest(duplicate, backupID: "backup-1"))
    }

    func testManifestIdentityAndCardIDChecked() {
        let m = manifest(entries: [
            .init(kind: "skin", target: "strip.png", existed: true, storage: "skin__strip.png"),
        ])
        XCTAssertFalse(BackupPolicy.isValidManifest(m, backupID: "other"))
        XCTAssertFalse(BackupPolicy.isSafePathComponent("../card"))
        XCTAssertFalse(BackupPolicy.isSafePathComponent(""))
        XCTAssertTrue(BackupPolicy.isSafePathComponent("card-1"))
    }
}
