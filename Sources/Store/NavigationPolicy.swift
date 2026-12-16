import Foundation

enum NavDecision: Equatable {
    case allow
    case checkoutSheet(URL)
    case safari(URL)
    case external(URL)
    case block
}

enum NavigationPolicy {
    static func decide(url: URL, isMainFrame: Bool) -> NavDecision {
        guard let scheme = url.scheme?.lowercased() else {
            return .block
        }

        guard scheme == "http" || scheme == "https" else {
            return isMainFrame ? .external(url) : .block
        }

        guard let host = url.host?.lowercased(), !host.isEmpty else {
            return .block
        }

        if isAirCardsHost(host) || isClerkHost(host) {
            return .allow
        }

        guard scheme == "https" else {
            return .block
        }

        guard isMainFrame else {
            return .allow
        }

        if host == "checkout.stripe.com" {
            return .checkoutSheet(url)
        }

        return .safari(url)
    }

    static func productID(from url: URL) -> String? {
        let segments = url.path.split(
            separator: "/",
            omittingEmptySubsequences: true
        )

        guard segments.count >= 2 else {
            return nil
        }

        for index in 0..<(segments.count - 1) {
            let segment = segments[index]

            guard segment == "community" || segment == "wallpapers" else {
                continue
            }

            let candidate = segments[index + 1]

            guard candidate.utf8.count == 32,
                  candidate.utf8.allSatisfy({ byte in
                      switch byte {
                      case 48...57, 65...70, 97...102:
                          return true
                      default:
                          return false
                      }
                  }) else {
                continue
            }

            return String(candidate)
        }

        return nil
    }

    private static func isAirCardsHost(_ host: String) -> Bool {
        host == "aircards.org" || host.hasSuffix(".aircards.org")
    }

    private static func isClerkHost(_ host: String) -> Bool {
        host == "clerk.aircards.org"
            || host == "accounts.aircards.org"
            || host == "clerk.com"
            || host.hasSuffix(".clerk.com")
            || host.hasSuffix(".clerk.accounts.dev")
    }
}
