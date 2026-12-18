// SPDX-License-Identifier: GPL-3.0-only

import Foundation
import XCTest

final class NavigationPolicyTests: XCTestCase {
    func testAirCardsMainFrameIsAllowed() {
        XCTAssertEqual(decision("https://aircards.org/"), .allow)
        XCTAssertEqual(decision("https://www.aircards.org/community"), .allow)
    }

    func testStripeCheckoutIsAllowed() {
        XCTAssertEqual(
            decision("https://checkout.stripe.com/c/pay/example"),
            .allow
        )
    }

    func testBankAuthenticationIsAllowed() {
        XCTAssertEqual(
            decision("https://3ds.example-bank.com/authenticate"),
            .allow
        )
    }

    func testExternalHTTPNavigationIsAllowed() {
        XCTAssertEqual(decision("http://example.com/"), .allow)
    }

    func testSubframeHTTPNavigationIsAllowed() {
        XCTAssertEqual(
            decision(
                "https://3ds.example-bank.com/challenge",
                isMainFrame: false
            ),
            .allow
        )

        XCTAssertEqual(
            decision("http://example.com/frame", isMainFrame: false),
            .allow
        )
    }

    func testBlankTargetOnAirCardsLoadsInMainWebView() {
        XCTAssertEqual(
            decision("https://aircards.org/", targetFrameIsNil: true),
            .loadInMain
        )

        XCTAssertEqual(
            decision(
                "https://community.aircards.org/posts",
                targetFrameIsNil: true
            ),
            .loadInMain
        )
    }

    func testBlankTargetOnExternalHostOpensInSafari() {
        // User-tapped external _blank links go to Safari instead of
        // spawning a new WKWebView popup per tap.
        XCTAssertEqual(
            decision("https://example.com/", targetFrameIsNil: true),
            .openInSafari
        )

        XCTAssertEqual(
            decision(
                "https://checkout.stripe.com/pay",
                targetFrameIsNil: true
            ),
            .openInSafari
        )
    }

    func testScriptWindowOpenOnExternalHostOpensPopup() {
        // window.open (not link-activated) keeps the real popup so
        // opener/close dependent flows keep working.
        XCTAssertEqual(
            decision(
                "https://example.com/",
                targetFrameIsNil: true,
                isLinkActivated: false
            ),
            .popup
        )
    }

    func testSimilarHostnamesAreNotAirCardsSubdomains() {
        for url in [
            "https://notaircards.org/",
            "https://aircards.org.example.com/",
            "https://aircards.org@unrelated.example/"
        ] {
            XCTAssertEqual(
                decision(url, targetFrameIsNil: true),
                .openInSafari,
                url
            )
        }
    }

    func testCommunicationSchemesOpenDirectly() {
        for url in [
            "mailto:hello@example.com",
            "tel:+15551234567",
            "sms:+15551234567",
            "facetime:hello@example.com"
        ] {
            XCTAssertEqual(decision(url), .openExternalDirect, url)
        }
    }

    func testStoreSchemesRequireConfirmation() {
        for url in [
            "itms-apps://apps.apple.com/app/id123456789",
            "itms://itunes.apple.com/app/id123456789",
            "market://details?id=org.example.app"
        ] {
            XCTAssertEqual(decision(url), .openExternalConfirm, url)
        }
    }

    func testAppleStoreAndMapsHostsRequireConfirmation() {
        for url in [
            "https://apps.apple.com/app/id123456789",
            "https://itunes.apple.com/app/id123456789",
            "https://maps.apple.com/?q=London",
            "http://apps.apple.com/app/id123456789",
            "https://preview.apps.apple.com/app/id123456789",
            "https://preview.itunes.apple.com/app/id123456789",
            "https://preview.maps.apple.com/"
        ] {
            XCTAssertEqual(decision(url), .openExternalConfirm, url)
            XCTAssertEqual(
                decision(url, targetFrameIsNil: true),
                .openExternalConfirm,
                url
            )
        }
    }

    func testSimilarAppleHostnamesRemainInWebView() {
        for url in [
            "https://notapps.apple.com/",
            "https://apps.apple.com.example.org/",
            "https://maps.apple.com.example.org/"
        ] {
            XCTAssertEqual(decision(url), .allow, url)
        }
    }

    func testJavaScriptAndFileSchemesAreCancelled() {
        XCTAssertEqual(decision("javascript:alert(1)"), .cancel)
        XCTAssertEqual(decision("file:///tmp/example.html"), .cancel)
    }

    func testInternalWebContentSchemesAreAllowed() {
        for url in [
            "about:blank",
            "blob:https://aircards.org/550e8400-e29b-41d4-a716-446655440000",
            "data:text/plain,Hello"
        ] {
            XCTAssertEqual(decision(url), .allow, url)
        }
    }

    func testUnknownSchemeRequiresConfirmation() {
        XCTAssertEqual(
            decision("example-app://open/resource"),
            .openExternalConfirm
        )
    }

    func testSchemeAndHostComparisonsAreCaseInsensitive() {
        XCTAssertEqual(
            decision("HTTPS://AIRCArDS.ORG/", targetFrameIsNil: true),
            .loadInMain
        )

        XCTAssertEqual(
            decision(
                "HtTpS://Community.AirCards.Org/",
                targetFrameIsNil: true
            ),
            .loadInMain
        )

        XCTAssertEqual(
            decision("HTTPS://APPS.APPLE.COM/app/id123456789"),
            .openExternalConfirm
        )

        XCTAssertEqual(
            decision("MAILTO:hello@example.com"),
            .openExternalDirect
        )

        XCTAssertEqual(decision("JaVaScRiPt:alert(1)"), .cancel)
        XCTAssertEqual(decision("FILE:///tmp/example.html"), .cancel)
        XCTAssertEqual(decision("ABOUT:blank"), .allow)
    }

    func testNilURLIsCancelled() {
        XCTAssertEqual(
            NavigationPolicy.decide(
                url: nil,
                isMainFrame: true,
                targetFrameIsNil: false
            ),
            .cancel
        )
    }

    private func decision(
        _ string: String,
        isMainFrame: Bool = true,
        targetFrameIsNil: Bool = false,
        isLinkActivated: Bool = true,
        file: StaticString = #filePath,
        line: UInt = #line
    ) -> NavigationPolicy.Decision {
        guard let url = URL(string: string) else {
            XCTFail("Invalid test URL: \(string)", file: file, line: line)
            return .cancel
        }

        return NavigationPolicy.decide(
            url: url,
            isMainFrame: isMainFrame,
            targetFrameIsNil: targetFrameIsNil,
            isLinkActivated: isLinkActivated
        )
    }
}
