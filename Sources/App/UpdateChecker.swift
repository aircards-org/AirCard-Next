// SPDX-License-Identifier: GPL-3.0-only
//
//  UpdateChecker.swift
//  Checks GitHub Releases for a newer AirCard Next version. Sideloaded
//  installs (Xcode, paid certificates, ...) get no store update prompt, so
//  the app checks itself: at most once a day, failures stay silent, and a
//  dismissed version is not announced again.
//

import Foundation

@MainActor
final class UpdateChecker: ObservableObject {
    static let shared = UpdateChecker()

    struct Release: Equatable {
        let version: String   // e.g. "0.2.5" (tag without the leading v)
        let url: URL          // release page on GitHub
    }

    /// Newer release found by the last check, if any.
    @Published private(set) var available: Release?
    @Published private(set) var checking = false
    /// True after a manual check that found nothing newer.
    @Published private(set) var upToDate = false
    /// True after a manual check that failed (offline, rate-limited, ...).
    @Published private(set) var checkFailed = false

    private let defaults = UserDefaults.standard
    private let lastCheckKey = "AirCardNext.updateLastCheck"
    private let dismissedKey = "AirCardNext.updateDismissedVersion"
    private let throttle: TimeInterval = 24 * 60 * 60

    private init() {
        if UITestSeed.seedUpdate {
            // CI screenshot seed: red dot visible, launch alert suppressed.
            available = Release(version: "99.0.0",
                                url: URL(string: "https://github.com/aircards-org/aircard-next/releases/latest")!)
            defaults.set("99.0.0", forKey: dismissedKey)
        }
    }

    /// Automatic check on launch; throttled to once a day, silent on failure.
    func checkIfDue() async {
        if let last = defaults.object(forKey: lastCheckKey) as? Date,
           Date().timeIntervalSince(last) < throttle {
            return
        }
        await check()
    }

    /// Manual check from About; ignores the throttle.
    func checkNow() async {
        upToDate = false
        checkFailed = false
        let succeeded = await check()
        if succeeded {
            upToDate = available == nil
        } else {
            checkFailed = true
        }
    }

    func dismiss(_ release: Release) {
        // Keep `available` so About keeps showing the update (red dot);
        // only the launch alert is suppressed for this version.
        defaults.set(release.version, forKey: dismissedKey)
    }

    /// Whether the launch alert should show for the found release.
    var shouldAnnounce: Bool {
        guard let available else { return false }
        return defaults.string(forKey: dismissedKey) != available.version
    }

    /// Returns true only when GitHub answered with a usable release.
    @discardableResult
    private func check() async -> Bool {
        guard !checking else { return false }
        checking = true
        defer { checking = false }

        var request = URLRequest(
            url: URL(string: "https://api.github.com/repos/aircards-org/aircard-next/releases/latest")!,
            timeoutInterval: 15)
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        request.setValue("AirCardNext/\(Brand.version)", forHTTPHeaderField: "User-Agent")

        guard let (data, response) = try? await URLSession.shared.data(for: request),
              (response as? HTTPURLResponse)?.statusCode == 200,
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let tag = json["tag_name"] as? String,
              let page = (json["html_url"] as? String).flatMap(URL.init(string:))
        else { return false }  // silent: offline, rate-limited, or no release yet

        defaults.set(Date(), forKey: lastCheckKey)

        let latest = tag.hasPrefix("v") ? String(tag.dropFirst()) : tag
        available = Self.isNewer(latest, than: Brand.version)
            ? Release(version: latest, url: page)
            : nil
        return true
    }

    /// Numeric dotted-version comparison ("0.2.10" > "0.2.9").
    static func isNewer(_ candidate: String, than current: String) -> Bool {
        let a = candidate.split(separator: ".").map { Int($0.prefix(while: \.isNumber)) ?? 0 }
        let b = current.split(separator: ".").map { Int($0.prefix(while: \.isNumber)) ?? 0 }
        for i in 0..<max(a.count, b.count) {
            let x = i < a.count ? a[i] : 0
            let y = i < b.count ? b[i] : 0
            if x != y { return x > y }
        }
        return false
    }
}
