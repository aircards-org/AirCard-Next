// SPDX-License-Identifier: GPL-3.0-only

import Foundation
import XCTest

final class DownloadPolicyTests: XCTestCase {
    private let fixedDate = Date(timeIntervalSince1970: 1_700_000_000)
    private let secondsPerDay: TimeInterval = 86_400

    func testAttachmentTriggersDownload() {
        XCTAssertTrue(
            DownloadPolicy.shouldDownload(
                mimeType: "image/png",
                contentDisposition: "attachment; filename=\"photo.png\"",
                canShowMIMEType: true
            )
        )
    }

    func testAttachmentComparisonIsCaseInsensitive() {
        XCTAssertTrue(
            DownloadPolicy.shouldDownload(
                mimeType: "application/pdf",
                contentDisposition: "AtTaChMeNt; filename=\"document.pdf\"",
                canShowMIMEType: true
            )
        )
    }

    func testUnsupportedMIMETypeTriggersDownload() {
        XCTAssertTrue(
            DownloadPolicy.shouldDownload(
                mimeType: "application/x-example",
                contentDisposition: nil,
                canShowMIMEType: false
            )
        )

        XCTAssertTrue(
            DownloadPolicy.shouldDownload(
                mimeType: nil,
                contentDisposition: nil,
                canShowMIMEType: false
            )
        )
    }

    func testInlinePNGDoesNotTriggerDownload() {
        XCTAssertFalse(
            DownloadPolicy.shouldDownload(
                mimeType: "image/png",
                contentDisposition: "inline",
                canShowMIMEType: true
            )
        )

        XCTAssertFalse(
            DownloadPolicy.shouldDownload(
                mimeType: "image/png",
                contentDisposition: nil,
                canShowMIMEType: true
            )
        )
    }

    func testInlinePDFDoesNotTriggerDownload() {
        XCTAssertFalse(
            DownloadPolicy.shouldDownload(
                mimeType: "application/pdf",
                contentDisposition: "inline",
                canShowMIMEType: true
            )
        )
    }

    func testBinaryAndZIPTypesAlwaysTriggerDownload() {
        for mimeType in [
            "application/octet-stream",
            "application/zip",
            "APPLICATION/ZIP",
            "application/octet-stream; charset=binary"
        ] {
            XCTAssertTrue(
                DownloadPolicy.shouldDownload(
                    mimeType: mimeType,
                    contentDisposition: nil,
                    canShowMIMEType: true
                ),
                mimeType
            )
        }
    }

    func testImageMIMETypesAreRecognized() {
        for mimeType in [
            "image/png",
            "image/jpeg",
            "image/heic",
            "image/webp",
            "image/gif",
            "IMAGE/PNG",
            "image/jpeg; charset=binary"
        ] {
            XCTAssertTrue(
                DownloadPolicy.isImage(
                    mimeType: mimeType,
                    filename: "download"
                ),
                mimeType
            )
        }
    }

    func testImageFilenameExtensionsAreRecognized() {
        for filename in [
            "photo.png",
            "photo.jpg",
            "photo.jpeg",
            "photo.heic",
            "photo.heif",
            "photo.webp",
            "photo.gif",
            "photo.bmp",
            "photo.tiff",
            "PHOTO.PNG",
            "PHOTO.JPEG"
        ] {
            XCTAssertTrue(
                DownloadPolicy.isImage(
                    mimeType: nil,
                    filename: filename
                ),
                filename
            )
        }
    }

    func testImageExtensionFallbackWithGenericMIMEType() {
        XCTAssertTrue(
            DownloadPolicy.isImage(
                mimeType: "application/octet-stream",
                filename: "photo.webp"
            )
        )
    }

    func testSVGAndPDFAreNotImages() {
        XCTAssertFalse(
            DownloadPolicy.isImage(
                mimeType: "image/svg+xml",
                filename: "drawing.svg"
            )
        )

        XCTAssertFalse(
            DownloadPolicy.isImage(
                mimeType: "IMAGE/SVG+XML",
                filename: "drawing.png"
            )
        )

        XCTAssertFalse(
            DownloadPolicy.isImage(
                mimeType: nil,
                filename: "drawing.SVG"
            )
        )

        XCTAssertFalse(
            DownloadPolicy.isImage(
                mimeType: "application/pdf",
                filename: "document.pdf"
            )
        )
    }

    func testSanitizationRemovesPathTraversal() {
        XCTAssertEqual(
            DownloadPolicy.sanitizedFilename(
                suggested: "../../x.png",
                mimeType: "image/png"
            ),
            "x.png"
        )

        XCTAssertEqual(
            DownloadPolicy.sanitizedFilename(
                suggested: "..\\..\\folder\\photo.jpeg",
                mimeType: "image/jpeg"
            ),
            "photo.jpeg"
        )

        XCTAssertEqual(
            DownloadPolicy.sanitizedFilename(
                suggested: "/tmp\\folder/image.webp",
                mimeType: nil
            ),
            "image.webp"
        )
    }

    func testSanitizationRemovesReservedCharacters() {
        XCTAssertEqual(
            DownloadPolicy.sanitizedFilename(
                suggested: "a:b*c?d\"e<f>g|h.png",
                mimeType: "image/png"
            ),
            "abcdefgh.png"
        )
    }

    func testSanitizationRemovesControlCharacters() {
        XCTAssertEqual(
            DownloadPolicy.sanitizedFilename(
                suggested: "a\u{0000}b\u{001F}c.png",
                mimeType: nil
            ),
            "abc.png"
        )
    }

    func testSanitizationTrimsAndCollapsesWhitespace() {
        XCTAssertEqual(
            DownloadPolicy.sanitizedFilename(
                suggested: "   ...   My    holiday   photo.png   ",
                mimeType: "image/png"
            ),
            "My holiday photo.png"
        )
    }

    func testSanitizationCapsLengthAndPreservesExtension() {
        let suggested = String(repeating: "a", count: 200) + ".png"

        let result = DownloadPolicy.sanitizedFilename(
            suggested: suggested,
            mimeType: "image/png"
        )

        XCTAssertEqual(result.count, 80)
        XCTAssertTrue(result.hasSuffix(".png"))
        XCTAssertEqual(result, String(repeating: "a", count: 76) + ".png")
    }

    func testSanitizationCapsLengthAfterAddingDerivedExtension() {
        let result = DownloadPolicy.sanitizedFilename(
            suggested: String(repeating: "a", count: 200),
            mimeType: "image/png"
        )

        XCTAssertEqual(result.count, 80)
        XCTAssertTrue(result.hasSuffix(".png"))
    }

    func testEmptyFilenameFallsBackToDownload() {
        let suggestions: [String?] = [
            nil,
            "",
            "   ",
            "...",
            "..",
            ":*?\"<>|"
        ]

        for suggestion in suggestions {
            XCTAssertEqual(
                DownloadPolicy.sanitizedFilename(
                    suggested: suggestion,
                    mimeType: "image/png"
                ),
                "download.png"
            )
        }

        XCTAssertEqual(
            DownloadPolicy.sanitizedFilename(
                suggested: nil,
                mimeType: nil
            ),
            "download"
        )
    }

    func testMissingExtensionIsDerivedFromMIMEType() {
        let cases: [(mimeType: String, expected: String)] = [
            ("image/png", "photo.png"),
            ("image/jpeg", "photo.jpg"),
            ("image/webp", "photo.webp"),
            ("image/heic", "photo.heic"),
            ("image/gif", "photo.gif"),
            ("application/pdf", "photo.pdf"),
            ("application/zip", "photo.zip"),
            ("IMAGE/PNG", "photo.png"),
            ("image/jpeg; charset=binary", "photo.jpg"),
            ("application/octet-stream", "photo")
        ]

        for testCase in cases {
            XCTAssertEqual(
                DownloadPolicy.sanitizedFilename(
                    suggested: "photo",
                    mimeType: testCase.mimeType
                ),
                testCase.expected,
                testCase.mimeType
            )
        }
    }

    func testExistingExtensionIsPreserved() {
        XCTAssertEqual(
            DownloadPolicy.sanitizedFilename(
                suggested: "photo.jpeg",
                mimeType: "image/jpeg"
            ),
            "photo.jpeg"
        )

        XCTAssertEqual(
            DownloadPolicy.sanitizedFilename(
                suggested: "archive.tar.gz",
                mimeType: "application/zip"
            ),
            "archive.tar.gz"
        )
    }

    func testDestinationFilenameUsesLocalDatePrefix() {
        let filename = DownloadPolicy.destinationFilename(
            suggested: "photo.png",
            mimeType: "image/png",
            date: fixedDate,
            existingNames: []
        )

        XCTAssertEqual(filename, expectedDatePrefix() + "photo.png")

        XCTAssertNotNil(
            filename.range(
                of: #"^[0-9]{8}-[0-9]{6}-photo\.png$"#,
                options: .regularExpression
            )
        )
    }

    func testDestinationFilenameAddsCollisionSuffixBeforeExtension() {
        let prefix = expectedDatePrefix()

        let filename = DownloadPolicy.destinationFilename(
            suggested: "photo.png",
            mimeType: "image/png",
            date: fixedDate,
            existingNames: [prefix + "photo.png"]
        )

        XCTAssertEqual(filename, prefix + "photo-1.png")
    }

    func testDestinationFilenameSkipsExistingCollisionSuffixes() {
        let prefix = expectedDatePrefix()

        let filename = DownloadPolicy.destinationFilename(
            suggested: "photo.png",
            mimeType: "image/png",
            date: fixedDate,
            existingNames: [
                prefix + "photo.png",
                prefix + "photo-1.png",
                prefix + "photo-2.png"
            ]
        )

        XCTAssertEqual(filename, prefix + "photo-3.png")
    }

    func testDestinationFilenameHandlesExtensionlessCollision() {
        let prefix = expectedDatePrefix()

        let filename = DownloadPolicy.destinationFilename(
            suggested: "document",
            mimeType: nil,
            date: fixedDate,
            existingNames: [
                prefix + "document",
                prefix + "document-1"
            ]
        )

        XCTAssertEqual(filename, prefix + "document-2")
    }

    func testRetentionKeepsNewestTwentyFiles() {
        let files = (0..<25).map { index in
            DownloadPolicy.StoredFile(
                name: "file-\(index).png",
                modified: fixedDate.addingTimeInterval(-TimeInterval(index))
            )
        }

        let names = DownloadPolicy.filesToPrune(
            Array(files.reversed()),
            now: fixedDate,
            pendingName: nil
        )

        XCTAssertEqual(
            names,
            [
                "file-20.png",
                "file-21.png",
                "file-22.png",
                "file-23.png",
                "file-24.png"
            ]
        )
    }

    func testRetentionDropsFilesOlderThanFourteenDays() {
        let files = [
            DownloadPolicy.StoredFile(
                name: "recent.png",
                modified: fixedDate.addingTimeInterval(-secondsPerDay)
            ),
            DownloadPolicy.StoredFile(
                name: "boundary.png",
                modified: fixedDate.addingTimeInterval(-14 * secondsPerDay)
            ),
            DownloadPolicy.StoredFile(
                name: "expired.png",
                modified: fixedDate.addingTimeInterval(-14 * secondsPerDay - 1)
            ),
            DownloadPolicy.StoredFile(
                name: "ancient.png",
                modified: fixedDate.addingTimeInterval(-30 * secondsPerDay)
            )
        ]

        let names = DownloadPolicy.filesToPrune(
            files,
            now: fixedDate,
            pendingName: nil
        )

        XCTAssertEqual(names, ["ancient.png", "expired.png"])
    }

    func testRetentionNeverDropsExpiredPendingFile() {
        let files = [
            DownloadPolicy.StoredFile(
                name: "pending.png",
                modified: fixedDate.addingTimeInterval(-30 * secondsPerDay)
            ),
            DownloadPolicy.StoredFile(
                name: "expired.png",
                modified: fixedDate.addingTimeInterval(-20 * secondsPerDay)
            )
        ]

        let names = DownloadPolicy.filesToPrune(
            files,
            now: fixedDate,
            pendingName: "pending.png"
        )

        XCTAssertEqual(names, ["expired.png"])
    }

    func testRetentionNeverDropsPendingFileBeyondCountLimit() {
        let files = (0..<23).map { index in
            DownloadPolicy.StoredFile(
                name: "file-\(index).png",
                modified: fixedDate.addingTimeInterval(-TimeInterval(index))
            )
        }

        let names = DownloadPolicy.filesToPrune(
            files,
            now: fixedDate,
            pendingName: "file-22.png"
        )

        XCTAssertEqual(names, ["file-20.png", "file-21.png"])
        XCTAssertFalse(names.contains("file-22.png"))
    }

    func testRetentionReturnsSortedNames() {
        let expiredDate = fixedDate.addingTimeInterval(-15 * secondsPerDay)

        let files = ["z.png", "b.png", "a.png"].map { name in
            DownloadPolicy.StoredFile(
                name: name,
                modified: expiredDate
            )
        }

        XCTAssertEqual(
            DownloadPolicy.filesToPrune(
                files,
                now: fixedDate,
                pendingName: nil
            ),
            ["a.png", "b.png", "z.png"]
        )
    }

    func testRetentionHandlesEmptyFileList() {
        XCTAssertEqual(
            DownloadPolicy.filesToPrune(
                [],
                now: fixedDate,
                pendingName: nil
            ),
            []
        )
    }

    private func expectedDatePrefix() -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.timeZone = .current
        formatter.dateFormat = "yyyyMMdd-HHmmss-"
        return formatter.string(from: fixedDate)
    }
}
