import Foundation
import XCTest
@testable import AirCardNext

final class NavigationPolicyTests: XCTestCase {

    // MARK: - Navigation decisions

    func testAircardsDomainIsAllowed() throws {
        let url = try XCTUnwrap(URL(string: "https://aircards.org/"))
        let decision = NavigationPolicy.decide(
            url: url,
            isMainFrame: true
        )

        guard case .allow = decision else {
            XCTFail("Expected .allow for aircards.org, got \(decision)")
            return
        }
    }

    func testAircardsCommunityPageIsAllowed() throws {
        let url = try XCTUnwrap(
            URL(string: "https://aircards.org/zh-CN/community/")
        )
        let decision = NavigationPolicy.decide(
            url: url,
            isMainFrame: true
        )

        guard case .allow = decision else {
            XCTFail("Expected .allow for an Aircards page, got \(decision)")
            return
        }
    }

    func testStripeCheckoutOpensCheckoutSheet() throws {
        let url = try XCTUnwrap(
            URL(string: "https://checkout.stripe.com/c/pay/cs_test_123")
        )
        let decision = NavigationPolicy.decide(
            url: url,
            isMainFrame: true
        )

        guard case .checkoutSheet = decision else {
            XCTFail("Expected .checkoutSheet for Stripe Checkout, got \(decision)")
            return
        }
    }

    func testOtherHTTPSURLUsesSafari() throws {
        let url = try XCTUnwrap(
            URL(string: "https://example.com/articles/123?source=aircard")
        )
        let decision = NavigationPolicy.decide(
            url: url,
            isMainFrame: true
        )

        guard case .safari = decision else {
            XCTFail("Expected .safari for an external HTTPS URL, got \(decision)")
            return
        }
    }

    func testMailtoURLUsesExternalHandler() throws {
        let url = try XCTUnwrap(
            URL(string: "mailto:support@example.com")
        )
        let decision = NavigationPolicy.decide(
            url: url,
            isMainFrame: true
        )

        guard case .external = decision else {
            XCTFail("Expected .external for a mailto URL, got \(decision)")
            return
        }
    }

    func testClerkDomainIsAllowed() throws {
        let url = try XCTUnwrap(
            URL(string: "https://accounts.clerk.com/sign-in")
        )
        let decision = NavigationPolicy.decide(
            url: url,
            isMainFrame: true
        )

        guard case .allow = decision else {
            XCTFail("Expected .allow for a Clerk domain, got \(decision)")
            return
        }
    }

    // MARK: - Product IDs

    func testProductIDFromLocalizedCommunityURLWithTrailingSlash() throws {
        let expectedID = "0123456789abcdef0123456789abcdef"
        let url = try XCTUnwrap(
            URL(string: "https://aircards.org/zh-CN/community/\(expectedID)/")
        )

        XCTAssertEqual(
            NavigationPolicy.productID(from: url),
            expectedID
        )
    }

    func testProductIDFromLocalizedWallpapersURL() throws {
        let expectedID = "abcdef0123456789abcdef0123456789"
        let url = try XCTUnwrap(
            URL(string: "https://aircards.org/en/wallpapers/\(expectedID)")
        )

        XCTAssertEqual(
            NavigationPolicy.productID(from: url),
            expectedID
        )
    }

    func testProductIDReturnsNilForHomepage() throws {
        let url = try XCTUnwrap(
            URL(string: "https://aircards.org/")
        )

        XCTAssertNil(NavigationPolicy.productID(from: url))
    }

    func testProductIDReturnsNilForUnmatchedPath() throws {
        let url = try XCTUnwrap(
            URL(string: "https://aircards.org/en/about")
        )

        XCTAssertNil(NavigationPolicy.productID(from: url))
    }

    func testProductIDReturnsNilForMissingID() throws {
        let url = try XCTUnwrap(
            URL(string: "https://aircards.org/zh-CN/community/")
        )

        XCTAssertNil(NavigationPolicy.productID(from: url))
    }

    func testProductIDReturnsNilForShortID() throws {
        let url = try XCTUnwrap(
            URL(string: "https://aircards.org/en/wallpapers/0123456789abcdef")
        )

        XCTAssertNil(NavigationPolicy.productID(from: url))
    }

    func testProductIDReturnsNilForNonHexadecimalID() throws {
        let url = try XCTUnwrap(
            URL(string: "https://aircards.org/zh-CN/community/0123456789abcdef0123456789abcdeg/")
        )

        XCTAssertNil(NavigationPolicy.productID(from: url))
    }
}
