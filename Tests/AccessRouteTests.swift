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
