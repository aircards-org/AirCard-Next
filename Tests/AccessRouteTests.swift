// SPDX-License-Identifier: GPL-3.0-only
import XCTest

final class AccessRouteTests: XCTestCase {
    func testAutomaticTriesWorseQueryThenHotd0g() {
        XCTAssertEqual(AccessRoute.automatic.channelOrder(worseQueryAvailable: true),
                       [.worseQuery, .hotd0g])
    }

    func testPreferHotd0gReversesOrder() {
        XCTAssertEqual(AccessRoute.preferHotd0g.channelOrder(worseQueryAvailable: true),
                       [.hotd0g, .worseQuery])
    }

    func testWorseQueryOnlyExcludesHotd0gWhenAvailable() {
        XCTAssertEqual(AccessRoute.worseQueryOnly.channelOrder(worseQueryAvailable: true),
                       [.worseQuery])
    }

    func testUnavailableWorseQueryAlwaysFallsBackToHotd0g() {
        for route in AccessRoute.allCases {
            XCTAssertEqual(route.channelOrder(worseQueryAvailable: false), [.hotd0g],
                           "\(route) must not lock the user out")
        }
    }

    func testRawValuesAreStableForPersistence() {
        XCTAssertEqual(AccessRoute.automatic.rawValue, 0)
        XCTAssertEqual(AccessRoute.preferHotd0g.rawValue, 1)
        XCTAssertEqual(AccessRoute.worseQueryOnly.rawValue, 2)
        XCTAssertNil(AccessRoute(rawValue: 99))
    }
}

extension AccessRouteTests {
    // MARK: - App Group policy

    func testOnlyExactSoleAppGroupIsAccepted() {
        XCTAssertEqual(AppGroupPolicy.select(entitled: ["group.org.aircards.next"]),
                       "group.org.aircards.next")
        XCTAssertNil(AppGroupPolicy.select(entitled: []))
        XCTAssertNil(AppGroupPolicy.select(entitled: ["group.com.example.other"]))
        XCTAssertNil(AppGroupPolicy.select(entitled: ["group.org.aircards.next",
                                                      "group.com.example.other"]))
        XCTAssertNil(AppGroupPolicy.select(entitled: ["group.org.aircards.next",
                                                      "group.org.aircards.next"]))
    }

    // MARK: - Grant verification

    func testOnlySuccessfulOpenVerifies() {
        XCTAssertTrue(GrantVerification.classify(errnoValue: nil).isSuccess)
        XCTAssertEqual(GrantVerification.classify(errnoValue: ENOENT), .missing)
        XCTAssertEqual(GrantVerification.classify(errnoValue: EPERM), .denied)
        for code in [EACCES, ELOOP, EMFILE, EIO] {
            XCTAssertFalse(GrantVerification.classify(errnoValue: code).isSuccess,
                           "errno \(code) must not verify")
        }
    }

    // MARK: - Route generation

    func testRouteChangeInvalidatesStaleGeneration() {
        var state = RouteState(route: .automatic)
        let stale = state.generation
        XCTAssertTrue(state.requestRoute(.worseQueryOnly))
        XCTAssertFalse(state.isCurrent(stale))
        XCTAssertTrue(state.isCurrent(state.generation))
        // Re-selecting the same route does not invalidate grants.
        let current = state.generation
        XCTAssertFalse(state.requestRoute(.worseQueryOnly))
        XCTAssertEqual(state.generation, current)
    }

    func testRouteChangeDeferredDuringTransaction() {
        var state = RouteState(route: .automatic)
        state.beginTransaction()
        XCTAssertFalse(state.requestRoute(.preferHotd0g))
        XCTAssertEqual(state.route, .automatic)
        XCTAssertTrue(state.hasPendingRoute)
        let generation = state.generation
        XCTAssertTrue(state.endTransaction())
        XCTAssertEqual(state.route, .preferHotd0g)
        XCTAssertFalse(state.isCurrent(generation))
    }

    func testDeferredChangeBackToCurrentRouteCancels() {
        var state = RouteState(route: .automatic)
        state.beginTransaction()
        _ = state.requestRoute(.worseQueryOnly)
        _ = state.requestRoute(.automatic)
        XCTAssertFalse(state.hasPendingRoute)
        XCTAssertFalse(state.endTransaction())
        XCTAssertEqual(state.route, .automatic)
    }
}
