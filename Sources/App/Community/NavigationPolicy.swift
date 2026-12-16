// SPDX-License-Identifier: GPL-3.0-only

import Foundation

enum NavigationPolicy {
    enum Decision: Equatable {
        case allow
        case loadInMain
        case popup
        case openExternalDirect
        case openExternalConfirm
        case cancel
    }

    static func decide(
        url: URL?,
        isMainFrame: Bool,
        targetFrameIsNil: Bool
    ) -> Decision {
        guard let url, let scheme = url.scheme?.lowercased() else {
            return .cancel
        }

        // Frame-specific restrictions may be introduced in the future.
        _ = isMainFrame

        switch scheme {
        case "javascript", "file":
            return .cancel

        case "about", "blob", "data":
            return .allow

        case "mailto", "tel", "sms", "facetime":
            return .openExternalDirect

        case "itms-apps", "itms", "market":
            return .openExternalConfirm

        case "http", "https":
            let host = url.host?.lowercased() ?? ""

            if matches(host, domain: "apps.apple.com")
                || matches(host, domain: "itunes.apple.com")
                || matches(host, domain: "maps.apple.com") {
                return .openExternalConfirm
            }

            if targetFrameIsNil {
                return matches(host, domain: "aircards.org")
                    ? .loadInMain
                    : .popup
            }

            // Checkout and payment authentication may navigate to arbitrary hosts.
            return .allow

        default:
            return .openExternalConfirm
        }
    }

    private static func matches(_ host: String, domain: String) -> Bool {
        host == domain || host.hasSuffix("." + domain)
    }
}
