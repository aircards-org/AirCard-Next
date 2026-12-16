import Foundation
import WebKit

@MainActor
enum WebViewFactory {
    private static let processPool = WKProcessPool()
    private static let websiteDataStore = WKWebsiteDataStore.default()
    private static let bridgeHandlerName = "aircard"
    private static let userAgentSuffix = "AirCardNext/0.1.0"

    private static let bridgeSource: String = {
        guard let url = Bundle.main.url(
            forResource: "bridge",
            withExtension: "js"
        ) ?? Bundle.main.url(
            forResource: "bridge",
            withExtension: "js",
            subdirectory: "Resources"
        ) else {
            preconditionFailure("bridge.js resource not found")
        }

        do {
            return try String(contentsOf: url, encoding: .utf8)
        } catch {
            preconditionFailure("Failed to read bridge.js: \(error.localizedDescription)")
        }
    }()

    static func makeStoreWebView(
        router: AppRouter,
        session: SessionStore
    ) -> WKWebView {
        let configuration = makeConfiguration()
        let contentController = configuration.userContentController

        let bridgeScript = WKUserScript(
            source: bridgeSource,
            injectionTime: .atDocumentStart,
            forMainFrameOnly: true,
            in: .page
        )

        contentController.addUserScript(bridgeScript)

        let bridgeRouter = BridgeRouter(
            router: router,
            session: session
        )

        contentController.addScriptMessageHandler(
            bridgeRouter,
            contentWorld: .page,
            name: bridgeHandlerName
        )

        let applicationName = configuration.applicationNameForUserAgent

        configuration.applicationNameForUserAgent = [
            applicationName,
            userAgentSuffix
        ]
        .compactMap { $0 }
        .filter { !$0.isEmpty }
        .joined(separator: " ")

        let webView = WKWebView(
            frame: .zero,
            configuration: configuration
        )

        webView.allowsBackForwardNavigationGestures = true

        configureCustomUserAgent(for: webView)

        return webView
    }

    static func makeCheckoutWebView() -> WKWebView {
        let configuration = makeConfiguration()

        let webView = WKWebView(
            frame: .zero,
            configuration: configuration
        )

        webView.allowsBackForwardNavigationGestures = true

        return webView
    }

    private static func makeConfiguration() -> WKWebViewConfiguration {
        let configuration = WKWebViewConfiguration()

        configuration.processPool = processPool
        configuration.websiteDataStore = websiteDataStore
        configuration.userContentController = WKUserContentController()

        return configuration
    }

    private static func configureCustomUserAgent(for webView: WKWebView) {
        let suffix = userAgentSuffix

        webView.evaluateJavaScript("navigator.userAgent") {
            [weak webView] result, error in

            guard let webView,
                  error == nil,
                  let userAgent = result as? String,
                  !userAgent.isEmpty else {
                return
            }

            let components = userAgent.split(separator: " ")

            if components.contains(Substring(suffix)) {
                webView.customUserAgent = userAgent
            } else {
                webView.customUserAgent = "\(userAgent) \(suffix)"
            }
        }
    }
}
