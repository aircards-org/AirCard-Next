import SwiftUI
import WebKit
import UIKit

struct CheckoutSheet: View {
    private let url: URL
    private let onFinish: (URL) -> Void
    private let onClose: () -> Void

    @State private var host: String
    @State private var isSecure: Bool

    init(
        url: URL,
        onFinish: @escaping (URL) -> Void,
        onClose: @escaping () -> Void
    ) {
        self.url = url
        self.onFinish = onFinish
        self.onClose = onClose
        _host = State(initialValue: url.host ?? "")
        _isSecure = State(initialValue: url.scheme?.lowercased() == "https")
    }

    var body: some View {
        VStack(spacing: 0) {
            ZStack {
                HStack(spacing: Tokens.space8) {
                    Image(systemName: isSecure ? "lock.fill" : "lock.open.fill")
                        .font(.caption)
                        .foregroundStyle(
                            isSecure
                                ? Tokens.textSecondary
                                : Tokens.destructive
                        )

                    Text(host)
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(Tokens.textPrimary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                }
                .padding(.horizontal, 72)
                .accessibilityElement(children: .combine)
                .accessibilityLabel(
                    isSecure ? "Secure connection, \(host)" : "Insecure connection, \(host)"
                )

                HStack {
                    Button(action: onClose) {
                        Image(systemName: "xmark")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(Tokens.textPrimary)
                            .frame(width: 44, height: 44)
                            .contentShape(Rectangle())
                    }
                    .accessibilityLabel("Close")

                    Spacer()
                }
                .padding(.horizontal, Tokens.space8)
            }
            .frame(height: 52)
            .background(Tokens.bgElevated)

            HairlineDivider()

            CheckoutWebView(
                url: url,
                host: $host,
                isSecure: $isSecure,
                onFinish: onFinish
            )
        }
        .background(Tokens.bgPrimary)
    }
}

private struct CheckoutWebView: UIViewRepresentable {
    let url: URL
    @Binding var host: String
    @Binding var isSecure: Bool
    let onFinish: (URL) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(parent: self)
    }

    func makeUIView(context: Context) -> WKWebView {
        let configuration = WKWebViewConfiguration()
        configuration.websiteDataStore = .default()
        configuration.defaultWebpagePreferences.allowsContentJavaScript = true

        let webView = WKWebView(frame: .zero, configuration: configuration)
        webView.navigationDelegate = context.coordinator
        webView.uiDelegate = context.coordinator
        webView.allowsBackForwardNavigationGestures = true
        webView.scrollView.keyboardDismissMode = .interactive
        webView.isOpaque = false
        webView.backgroundColor = UIColor(Tokens.bgPrimary)
        webView.scrollView.backgroundColor = UIColor(Tokens.bgPrimary)
        webView.load(URLRequest(url: url))

        return webView
    }

    func updateUIView(_ webView: WKWebView, context: Context) {
        context.coordinator.parent = self
    }

    static func dismantleUIView(
        _ webView: WKWebView,
        coordinator: Coordinator
    ) {
        coordinator.invalidate()
        webView.navigationDelegate = nil
        webView.uiDelegate = nil
        webView.stopLoading()
    }

    @MainActor
    final class Coordinator: NSObject, WKNavigationDelegate, WKUIDelegate {
        var parent: CheckoutWebView

        private var hasFinished = false
        private var isActive = true

        init(parent: CheckoutWebView) {
            self.parent = parent
        }

        func invalidate() {
            isActive = false
        }

        private func matches(_ host: String, domain: String) -> Bool {
            host == domain || host.hasSuffix("." + domain)
        }

        private func updateHost(_ url: URL) {
            guard isActive, !hasFinished, let host = url.host else {
                return
            }

            parent.host = host
            parent.isSecure = url.scheme?.lowercased() == "https"
        }

        private func finish(_ url: URL) {
            guard isActive, !hasFinished else {
                return
            }

            hasFinished = true
            parent.onFinish(url)
        }

        func webView(
            _ webView: WKWebView,
            decidePolicyFor navigationAction: WKNavigationAction,
            decisionHandler: @escaping (WKNavigationActionPolicy) -> Void
        ) {
            guard isActive, !hasFinished,
                  let url = navigationAction.request.url,
                  let scheme = url.scheme?.lowercased() else {
                decisionHandler(.cancel)
                return
            }

            let isMainFrame = navigationAction.targetFrame?.isMainFrame == true
            let host = url.host?.lowercased() ?? ""

            switch scheme {
            case "https":
                if isMainFrame, matches(host, domain: "aircards.org") {
                    decisionHandler(.cancel)
                    finish(url)
                    return
                }

                if isMainFrame {
                    updateHost(url)
                }

                if matches(host, domain: "stripe.com")
                    || matches(host, domain: "stripe.network") {
                    decisionHandler(.allow)
                    return
                }

                decisionHandler(.allow)

            case "http":
                decisionHandler(.cancel)

            case "about", "blob", "data":
                decisionHandler(isMainFrame ? .cancel : .allow)

            case "javascript", "file":
                decisionHandler(.cancel)

            default:
                decisionHandler(.cancel)

                guard !scheme.isEmpty else {
                    return
                }

                UIApplication.shared.open(url, options: [:])
            }
        }

        func webView(
            _ webView: WKWebView,
            decidePolicyFor navigationResponse: WKNavigationResponse,
            decisionHandler: @escaping (WKNavigationResponsePolicy) -> Void
        ) {
            guard isActive, !hasFinished else {
                decisionHandler(.cancel)
                return
            }

            if navigationResponse.isForMainFrame,
               let url = navigationResponse.response.url,
               url.scheme?.lowercased() == "https",
               let host = url.host?.lowercased(),
               matches(host, domain: "aircards.org") {
                decisionHandler(.cancel)
                finish(url)
                return
            }

            decisionHandler(.allow)
        }

        func webView(
            _ webView: WKWebView,
            didCommit navigation: WKNavigation!
        ) {
            if let url = webView.url {
                updateHost(url)
            }
        }

        func webView(
            _ webView: WKWebView,
            didFinish navigation: WKNavigation!
        ) {
            if let url = webView.url {
                updateHost(url)
            }
        }

        func webView(
            _ webView: WKWebView,
            didFailProvisionalNavigation navigation: WKNavigation!,
            withError error: Error
        ) {
            if let url = webView.url {
                updateHost(url)
            }
        }

        func webView(
            _ webView: WKWebView,
            createWebViewWith configuration: WKWebViewConfiguration,
            for navigationAction: WKNavigationAction,
            windowFeatures: WKWindowFeatures
        ) -> WKWebView? {
            guard isActive, !hasFinished,
                  navigationAction.targetFrame == nil else {
                return nil
            }

            webView.load(navigationAction.request)
            return nil
        }
    }
}
