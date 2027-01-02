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

/// The one App Group this app may use. Signing that strips, rewrites or
/// adds groups makes the worse_query channel unavailable; another
/// application's shared container is never selected or modified.
enum AppGroupPolicy {
    static let expected = "group.org.aircards.next"

    /// Returns the group only when the entitlement lists exactly the
    /// expected identifier and nothing else.
    static func select(entitled: [String]) -> String? {
        entitled == [expected] ? expected : nil
    }
}

/// Outcome of verifying a grant by actually opening the target. Only a
/// successful open is success: a missing target, a sandbox denial and
/// every other errno are distinct failures, none of which may be cached
/// as a successful grant.
enum GrantVerification: Equatable {
    case opened
    case missing          // ENOENT: the target vanished or never existed
    case denied           // EPERM: the sandbox still refuses the open
    case failed(Int32)    // EACCES, ELOOP, EMFILE, ...: a real failure

    var isSuccess: Bool { self == .opened }

    /// `errnoValue` is nil when the open succeeded.
    static func classify(errnoValue: Int32?) -> GrantVerification {
        guard let errnoValue else { return .opened }
        switch errnoValue {
        case ENOENT: return .missing
        case EPERM: return .denied
        default: return .failed(errnoValue)
        }
    }
}

/// Route selection state with a generation counter. Cached grants and
/// the acquired cards root belong to a generation; changing the route
/// advances it, so completions from the previous route are rejected
/// instead of repopulating the cache. Route changes requested during a
/// write/restore transaction are deferred until the transaction ends.
struct RouteState: Equatable {
    private(set) var route: AccessRoute
    private(set) var generation = 0
    private(set) var transactionDepth = 0
    private var pendingRoute: AccessRoute?

    init(route: AccessRoute) { self.route = route }

    var isInTransaction: Bool { transactionDepth > 0 }
    var hasPendingRoute: Bool { pendingRoute != nil }

    /// Applies `newRoute` unless a transaction is running, in which case
    /// it is deferred. Returns true when the effective route changed
    /// (and the generation advanced, invalidating cached grants).
    @discardableResult
    mutating func requestRoute(_ newRoute: AccessRoute) -> Bool {
        if isInTransaction {
            pendingRoute = newRoute == route ? nil : newRoute
            return false
        }
        return apply(newRoute)
    }

    mutating func beginTransaction() { transactionDepth += 1 }

    /// Ends a transaction; when the last one ends, a deferred route
    /// change is applied. Returns true when the route changed.
    @discardableResult
    mutating func endTransaction() -> Bool {
        transactionDepth = max(0, transactionDepth - 1)
        guard !isInTransaction, let pending = pendingRoute else { return false }
        pendingRoute = nil
        return apply(pending)
    }

    private mutating func apply(_ newRoute: AccessRoute) -> Bool {
        guard newRoute != route else { return false }
        route = newRoute
        generation += 1
        return true
    }

    func isCurrent(_ generation: Int) -> Bool { generation == self.generation }
}
