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
