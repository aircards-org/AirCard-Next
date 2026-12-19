// SPDX-License-Identifier: GPL-3.0-only
//
//  Brand.swift
//  App name, links and the L() localization helper.
//

import Foundation

/// NSLocalizedString wrapper. Keys are the English source strings; zh-Hans and
/// zh-Hant translations live in <lang>.lproj/Localizable.strings. A missing key
/// falls back to the English source.
func L(_ key: String) -> String { NSLocalizedString(key, comment: "") }

enum Brand {
    static let name = "AirCard Next"
    static let website = URL(string: "https://aircards.org/")!
    static let gitHub = URL(string: "https://github.com/aircards-org/aircard-next")!

    /// Upstream project this app is based on (GPL-3.0). Kept for attribution
    /// in About; the tools and card-face logic come from Facet.
    static let upstreamName = "Facet"
    static let upstreamDeveloper = "huami1314"
    static let upstreamGitHub = URL(string: "https://github.com/huami1314/Facet")!

    static var version: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0.2.1"
    }
    static var build: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "1"
    }

    /// Hardware model identifier (utsname.machine, e.g. "iPhone19,4" for
    /// iPhone Duo). Sent in the Community WebView UA so aircards.org can
    /// associate the signed-in user's current phone model; the site maps
    /// it to a marketing name. Simulator returns "arm64"/"x86_64".
    static let deviceModelIdentifier: String = {
        var sys = utsname()
        uname(&sys)
        return withUnsafePointer(to: &sys.machine) {
            $0.withMemoryRebound(to: CChar.self, capacity: 1) { String(cString: $0) }
        }
    }()

    /// Upstream compatibility string, kept in one place.
    static let osRange = "iOS 16.0 – 27.3 RC"
}
