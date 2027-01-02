// SPDX-License-Identifier: GPL-3.0-only

import Foundation
import XCTest

final class PassMetadataTests: XCTestCase {
    func testPaymentCardWithLast4() {
        let meta = PassMetadata.parse([
            "organizationName": "Aurora Bank",
            "logoText": "Aurora Platinum",
            "passTypeIdentifier": "paymentpass.com.apple",
            "paymentInformation": ["network": "Visa", "lastFourDigits": "4242"],
        ])
        XCTAssertEqual(meta.kind, .payment)
        XCTAssertEqual(meta.network, "Visa")
        XCTAssertEqual(meta.last4, "4242")
        XCTAssertEqual(meta.title, "Aurora Platinum")
    }

    func testMaskedSuffixKeepsOnlyLastFour() {
        let meta = PassMetadata.parse([
            "paymentInformation": ["primaryAccountNumberSuffix": "•••• •••• •••• 1005"],
        ])
        XCTAssertEqual(meta.last4, "1005")
    }

    func testShortSuffixIsRejected() {
        XCTAssertNil(PassMetadata.digitsSuffix("42"))
        XCTAssertEqual(PassMetadata.digitsSuffix("123456"), "3456")
    }

    func testTransitMarkerWins() {
        let meta = PassMetadata.parse([
            "organizationName": "Metro",
            "passTypeIdentifier": "paymentpass.com.apple.cn",
            "paymentInformation": ["transitInformation": ["fare": "stored"]],
        ])
        XCTAssertEqual(meta.kind, .transit)
    }

    func testBoardingPassIsOther() {
        let meta = PassMetadata.parse([
            "organizationName": "Airline",
            "boardingPass": ["transitType": "PKTransitTypeAir"],
        ])
        XCTAssertEqual(meta.kind, .other)
        XCTAssertFalse(meta.kind.isPrimary)
    }

    func testUnknownPassIsOther() {
        let meta = PassMetadata.parse(["organizationName": "Gym", "generic": [:]])
        XCTAssertEqual(meta.kind, .other)
        XCTAssertEqual(meta.last4, "")
    }

    func testPaymentPassTypeWithoutPaymentInfo() {
        let meta = PassMetadata.parse(["passTypeIdentifier": "paymentpass.com.apple"])
        XCTAssertEqual(meta.kind, .payment)
    }
}

extension PassMetadataTests {
    // MARK: - Classification precedence

    func testBoardingPassWithPaymentInfoIsOther() {
        let meta = PassMetadata.parse([
            "organizationName": "Airline",
            "boardingPass": ["transitType": "PKTransitTypeAir"],
            "paymentInformation": ["network": "Visa", "lastFourDigits": "4242"],
        ])
        XCTAssertEqual(meta.kind, .other)
    }

    func testStoreCardWithPaymentInfoIsOther() {
        let meta = PassMetadata.parse([
            "storeCard": ["primaryFields": []],
            "paymentInformation": ["network": "Visa"],
        ])
        XCTAssertEqual(meta.kind, .other)
    }

    func testFalseTransitMarkersDoNotClassify() {
        let meta = PassMetadata.parse([
            "passTypeIdentifier": "paymentpass.com.apple",
            "paymentInformation": [
                "network": "Visa",
                "supportsTransit": false,
                "transitionStyle": "fade",
                "transitInformation": [String: Any](),
            ],
        ])
        XCTAssertEqual(meta.kind, .payment)
    }

    func testMeaningfulTransitMarkerClassifies() {
        let meta = PassMetadata.parse([
            "paymentInformation": ["supportsTransit": true],
        ])
        XCTAssertEqual(meta.kind, .transit)
    }

    // MARK: - Privacy canaries

    func testNFCPayloadNeverBecomesNetwork() {
        let meta = PassMetadata.parse([
            "organizationName": "Aurora Bank",
            "nfc": ["message": "4242424242424242"],
            "paymentInformation": ["lastFourDigits": "4242"],
        ])
        XCTAssertEqual(meta.network, "")
        XCTAssertFalse(meta.title.contains("4242424242424242"))
    }

    func testFullNumberInDisplayMetadataIsMasked() {
        let meta = PassMetadata.parse([
            "organizationName": "Aurora 4242 4242 4242 4242",
            "logoText": "Card 4242424242424242",
            "description": "PAN 4242-4242-4242-4242 end",
            "paymentInformation": ["network": "4242424242424242"],
        ])
        for value in [meta.organization, meta.title, meta.network] {
            XCTAssertFalse(value.contains("4242424242424242"), value)
            XCTAssertFalse(value.contains("4242 4242"), value)
        }
        XCTAssertTrue(meta.title.contains("•••• 4242"))
        XCTAssertEqual(meta.network, "")
    }

    func testLogRedactionMasksNumbersAndPaths() {
        let line = MetadataPrivacy.redactLogLine(
            "[wallet] card 4242 4242 4242 4242 at /private/var/mobile/Library/Passes/Cards/SECRET.pkpass/pass.json")
        XCTAssertFalse(line.contains("4242 4242"))
        XCTAssertFalse(line.contains("SECRET"))
        XCTAssertTrue(line.contains("•••• 4242"))
    }

    func testShortNumbersAndHashesSurviveSanitization() {
        XCTAssertEqual(MetadataPrivacy.sanitizeDisplay("Route 66 Diner"), "Route 66 Diner")
        let hash = "sha256=abc1234567def"
        XCTAssertEqual(MetadataPrivacy.redactLogLine(hash), hash)
    }
}
