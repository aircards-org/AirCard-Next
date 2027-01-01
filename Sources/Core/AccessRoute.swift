// SPDX-License-Identifier: GPL-3.0-only
//
//  AccessRoute.swift
//  Which sandbox-escape channel grants a path first. Pure Foundation so
//  the routing table is unit-tested without a device.
//

import Foundation

enum AccessChannel: String, CaseIterable {
    case worseQuery
    case hotd0g

    var label: String {
        switch self {
        case .worseQuery: return "worse_query"
        case .hotd0g: return "hotd0g"
        }
    }
}

enum AccessRoute: Int, CaseIterable {
    /// worse_query first, hotd0g fallback in the same request.
    case automatic = 0
    /// hotd0g first, worse_query fallback.
    case preferHotd0g = 1
    /// worse_query only — but only where it can actually work. Where it
    /// cannot (patched build, App Group stripped by signing) hotd0g is
    /// still used, so the preference can never lock the user out.
    case worseQueryOnly = 2

    var label: String {
        switch self {
        case .automatic: return "Automatic"
        case .preferHotd0g: return "Prefer hotd0g"
        case .worseQueryOnly: return "worse_query only"
        }
    }

    func channelOrder(worseQueryAvailable: Bool) -> [AccessChannel] {
        guard worseQueryAvailable else { return [.hotd0g] }
        switch self {
        case .automatic: return [.worseQuery, .hotd0g]
        case .preferHotd0g: return [.hotd0g, .worseQuery]
        case .worseQueryOnly: return [.worseQuery]
        }
    }
}
