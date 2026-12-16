import Foundation
import WebKit

@MainActor
final class BridgeRouter: NSObject, WKScriptMessageHandlerWithReply {
    private let router: AppRouter
    private let session: SessionStore

    private static let capabilities = [
        "card.applyFromProduct",
        "nav.open",
        "ui.haptic"
    ]

    init(router: AppRouter, session: SessionStore) {
        self.router = router
        self.session = session
        super.init()
    }

    func userContentController(
        _ userContentController: WKUserContentController,
        didReceive message: WKScriptMessage,
        replyHandler: @escaping (Any?, String?) -> Void
    ) {
        guard Self.isTrustedOrigin(message.frameInfo) else {
            replyHandler(
                Self.failure(
                    code: "FORBIDDEN_ORIGIN",
                    message: "This page doesn't have permission to access native features."
                ),
                nil
            )
            return
        }

        guard let body = message.body as? [String: Any],
              let version = body["v"] as? Int,
              let method = body["method"] as? String,
              !method.isEmpty else {
            replyHandler(
                Self.failure(
                    code: "INVALID_REQUEST",
                    message: "Invalid request format."
                ),
                nil
            )
            return
        }

        guard version == 1 else {
            replyHandler(
                Self.failure(
                    code: "UNSUPPORTED",
                    message: "This protocol version isn't supported."
                ),
                nil
            )
            return
        }

        let params: [String: Any]

        if let rawParams = body["params"], !(rawParams is NSNull) {
            guard let dictionary = rawParams as? [String: Any] else {
                replyHandler(
                    Self.failure(
                        code: "INVALID_PARAMS",
                        message: "Invalid request parameter format."
                    ),
                    nil
                )
                return
            }

            params = dictionary
        } else {
            params = [:]
        }

        let response = handle(method: method, params: params)
        replyHandler(response, nil)
    }

    private func handle(
        method: String,
        params: [String: Any]
    ) -> [String: Any] {
        switch method {
        case "app.getInfo":
            return appInfo()

        case "card.applyFromProduct":
            return applyFromProduct(params: params)

        case "nav.open":
            return openRoute(params: params)

        case "auth.changed":
            Task { [session] in
                await session.refresh()
            }

            return Self.success()

        case "ui.haptic":
            return performHaptic(params: params)

        default:
            return Self.failure(
                code: "UNSUPPORTED",
                message: "This method isn't supported."
            )
        }
    }

    private func appInfo() -> [String: Any] {
        let bundle = Bundle.main

        let version = bundle.object(
            forInfoDictionaryKey: "CFBundleShortVersionString"
        ) as? String ?? "0.0.0"

        let build = bundle.object(
            forInfoDictionaryKey: "CFBundleVersion"
        ) as? String ?? "0"

        return Self.success([
            "version": version,
            "build": build,
            "platform": "ios",
            "capabilities": Self.capabilities
        ])
    }

    private func applyFromProduct(
        params: [String: Any]
    ) -> [String: Any] {
        guard let productID = Self.nonEmptyString(params["productId"]),
              let title = Self.nonEmptyString(params["title"]) else {
            return Self.failure(
                code: "INVALID_PARAMS",
                message: "The product ID or title is missing or invalid."
            )
        }

        router.openApply(productId: productID, title: title)

        return Self.success([
            "status": "presented"
        ])
    }

    private func openRoute(
        params: [String: Any]
    ) -> [String: Any] {
        guard let route = Self.nonEmptyString(params["route"]) else {
            return Self.failure(
                code: "INVALID_PARAMS",
                message: "The navigation destination is missing or invalid."
            )
        }

        switch route {
        case "cards", "purchased":
            router.selectedTab = 1

        case "tools":
            router.selectedTab = 2

        case "settings":
            router.selectedTab = 3

        default:
            return Self.failure(
                code: "UNSUPPORTED",
                message: "This navigation destination isn't supported."
            )
        }

        return Self.success()
    }

    private func performHaptic(
        params: [String: Any]
    ) -> [String: Any] {
        guard let style = Self.nonEmptyString(params["style"]) else {
            return Self.failure(
                code: "INVALID_PARAMS",
                message: "The haptic feedback type is missing or invalid."
            )
        }

        switch style {
        case "light":
            Haptics.light()

        case "success":
            Haptics.success()

        default:
            return Self.failure(
                code: "UNSUPPORTED",
                message: "This haptic feedback type isn't supported."
            )
        }

        return Self.success()
    }

    private static func isTrustedOrigin(_ frameInfo: WKFrameInfo) -> Bool {
        guard frameInfo.isMainFrame else {
            return false
        }

        let origin = frameInfo.securityOrigin

        guard origin.protocol.lowercased() == "https" else {
            return false
        }

        let host = origin.host.lowercased()

        return host == "aircards.org"
            || host.hasSuffix(".aircards.org")
    }

    private static func nonEmptyString(_ value: Any?) -> String? {
        guard let string = value as? String else {
            return nil
        }

        let trimmed = string.trimmingCharacters(
            in: .whitespacesAndNewlines
        )

        return trimmed.isEmpty ? nil : trimmed
    }

    private static func success(
        _ data: [String: Any] = [:]
    ) -> [String: Any] {
        [
            "ok": true,
            "data": data
        ]
    }

    private static func failure(
        code: String,
        message: String
    ) -> [String: Any] {
        [
            "ok": false,
            "error": [
                "code": code,
                "message": message
            ]
        ]
    }
}
