import Foundation
import WebKit

@MainActor
final class CookieSync: NSObject, WKHTTPCookieStoreObserver {
    static let shared = CookieSync()

    let storage: HTTPCookieStorage

    private let webCookieStore: WKHTTPCookieStore
    private let storageConfiguration: URLSessionConfiguration

    private var syncTask: Task<Void, Never>?
    private var generation: UInt64 = 0

    private override init() {
        // The ephemeral configuration provides isolated in-memory Cookie storage instead of shared system storage.
        let configuration = URLSessionConfiguration.ephemeral

        guard let cookieStorage = configuration.httpCookieStorage else {
            preconditionFailure("Unable to create isolated Cookie storage")
        }

        storageConfiguration = configuration
        storage = cookieStorage
        webCookieStore = WKWebsiteDataStore.default().httpCookieStore

        super.init()

        storage.cookieAcceptPolicy = .always
        webCookieStore.add(self)
    }

    func sync() async {
        if let syncTask {
            await syncTask.value
            return
        }

        let currentGeneration = generation

        let task = Task { @MainActor [weak self] in
            guard let self else {
                return
            }

            let cookies = await self.webCookieStore.allCookies()

            guard !Task.isCancelled,
                  self.generation == currentGeneration else {
                return
            }

            self.replaceCookies(with: cookies)
        }

        syncTask = task
        await task.value

        if generation == currentGeneration {
            syncTask = nil
        }
    }

    func clear() {
        generation &+= 1
        syncTask?.cancel()
        syncTask = nil

        for cookie in storage.cookies ?? [] {
            storage.deleteCookie(cookie)
        }
    }

    nonisolated func cookiesDidChange(
        in cookieStore: WKHTTPCookieStore
    ) {
        Task { @MainActor [weak self] in
            guard let self else {
                return
            }

            self.generation &+= 1
            self.syncTask?.cancel()
            self.syncTask = nil

            await self.sync()
        }
    }

    private func replaceCookies(with cookies: [HTTPCookie]) {
        let now = Date()

        let filteredCookies = cookies.filter { cookie in
            guard Self.isAirCardsDomain(cookie.domain) else {
                return false
            }

            if let expiresDate = cookie.expiresDate {
                return expiresDate > now
            }

            return true
        }

        let incomingKeys = Set(filteredCookies.map(CookieKey.init))

        for cookie in storage.cookies ?? [] {
            if !Self.isAirCardsDomain(cookie.domain)
                || !incomingKeys.contains(CookieKey(cookie)) {
                storage.deleteCookie(cookie)
            }
        }

        for cookie in filteredCookies {
            storage.setCookie(cookie)
        }
    }

    private static func isAirCardsDomain(_ domain: String) -> Bool {
        let normalized = domain
            .lowercased()
            .trimmingCharacters(in: CharacterSet(charactersIn: "."))

        return normalized == "aircards.org"
            || normalized.hasSuffix(".aircards.org")
    }

    private struct CookieKey: Hashable {
        let name: String
        let domain: String
        let path: String

        init(_ cookie: HTTPCookie) {
            name = cookie.name
            domain = cookie.domain.lowercased()
            path = cookie.path
        }
    }
}
