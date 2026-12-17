// SPDX-License-Identifier: GPL-3.0-only

import SwiftUI
import WebKit
import UIKit

// MARK: - Presentation models

private enum CommunityAlert: Identifiable {
    case downloadedImage(URL)
    case savedFile(String)
    case downloadFailed
    case savedToPhotos
    case photosDenied
    case openExternal(URL)

    var id: String {
        switch self {
        case .downloadedImage(let url):
            return "downloadedImage:\(url.absoluteString)"
        case .savedFile(let name):
            return "savedFile:\(name)"
        case .downloadFailed:
            return "downloadFailed"
        case .savedToPhotos:
            return "savedToPhotos"
        case .photosDenied:
            return "photosDenied"
        case .openExternal(let url):
            return "openExternal:\(url.absoluteString)"
        }
    }

    var title: String {
        switch self {
        case .downloadedImage:
            return L("Card Face Downloaded")
        case .savedFile:
            return L("Download Saved")
        case .downloadFailed:
            return L("Download Failed")
        case .savedToPhotos:
            return L("Saved to Photos")
        case .photosDenied:
            return L("Photos Access Needed")
        case .openExternal:
            return L("Open in Another App?")
        }
    }

    var message: String {
        switch self {
        case .downloadedImage:
            return L("Apply it to a Wallet card now, or save it to Photos.")
        case .savedFile(let name):
            return String(
                format: L("Saved to the app documents folder: %@"),
                name
            )
        case .downloadFailed:
            return L("The file couldn't be downloaded. Please try again.")
        case .savedToPhotos:
            return L("Open the Wallet Card tool and choose it from Photos.")
        case .photosDenied:
            return L("Photos access is needed to save images. You can allow it in Settings.")
        case .openExternal:
            return L("This link opens outside AirCard Next.")
        }
    }
}

private struct PopupWebView: Identifiable {
    let id = UUID()
    let webView: WKWebView
}

private struct ShareItem: Identifiable {
    let id = UUID()
    let url: URL
}

// MARK: - Web store

/// Main-thread-only owner of the persistent community web view and its delegates.
private final class CommunityWebStore: NSObject, ObservableObject {
    @Published var progress: Double = 0
    @Published var isLoading = false
    @Published var hasCommitted = false
    @Published var errorMessage: String?
    @Published var isDownloading = false
    @Published var alert: CommunityAlert?
    @Published var popup: PopupWebView?
    @Published var shareItem: ShareItem?

    let webView: WKWebView

    // The Community tab opens the website in the in-app language.
    // Switching language rebuilds this store (see RootView), so the
    // start URL is resolved once per store.
    private var startURL: URL {
        URL(string: "https://aircards.org\(LanguageManager.shared.current.websitePath)")!
    }

    private var startRequest: URLRequest {
        var request = URLRequest(url: startURL)
        request.setValue(LanguageManager.shared.current.acceptLanguage,
                         forHTTPHeaderField: "Accept-Language")
        return request
    }
    private let coordinator = CommunityWebCoordinator()
    private var observations: [NSKeyValueObservation] = []

    override init() {
        let configuration = WKWebViewConfiguration()

        // WebKit persists cookies and website data. Native code never reads
        // cookies or inspects the user's login state.
        configuration.websiteDataStore = WKWebsiteDataStore.default()
        configuration.preferences.javaScriptCanOpenWindowsAutomatically = false
        configuration.allowsInlineMediaPlayback = true
        configuration.applicationNameForUserAgent = "AirCardNext/\(Brand.version)"

        webView = WKWebView(frame: .zero, configuration: configuration)

        super.init()

        coordinator.store = self
        webView.navigationDelegate = coordinator
        webView.uiDelegate = coordinator
        webView.allowsBackForwardNavigationGestures = true
        webView.allowsLinkPreview = false
        webView.scrollView.contentInsetAdjustmentBehavior = .never

        #if DEBUG
        if #available(iOS 16.4, *) {
            webView.isInspectable = true
        }
        #endif

        let refreshControl = UIRefreshControl()
        refreshControl.addTarget(
            self,
            action: #selector(refreshChanged),
            for: .valueChanged
        )
        webView.scrollView.refreshControl = refreshControl

        observations = [
            webView.observe(
                \.estimatedProgress,
                options: [.initial, .new]
            ) { [weak self] webView, _ in
                self?.progress = webView.estimatedProgress
            },
            webView.observe(
                \.isLoading,
                options: [.initial, .new]
            ) { [weak self] webView, _ in
                self?.isLoading = webView.isLoading
            }
        ]

        webView.load(startRequest)
    }

    func retry() {
        errorMessage = nil

        if let url = webView.url,
           url.absoluteString != "about:blank" {
            webView.reload()
        } else {
            webView.load(startRequest)
        }
    }

    @objc func refreshChanged() {
        retry()
    }
}

// MARK: - Web coordinator

/// Main-thread-only delegate shared by the main web view and its popups.
private final class CommunityWebCoordinator: NSObject,
                                             WKNavigationDelegate,
                                             WKUIDelegate,
                                             WKDownloadDelegate {
    weak var store: CommunityWebStore?

    private struct DownloadRecord {
        var mimeType: String?
        var destinationURL: URL?
    }

    private var downloads: [ObjectIdentifier: DownloadRecord] = [:]

    // MARK: Navigation policy

    func webView(
        _ webView: WKWebView,
        decidePolicyFor navigationAction: WKNavigationAction,
        decisionHandler: @escaping (WKNavigationActionPolicy) -> Void
    ) {
        if navigationAction.shouldPerformDownload {
            decisionHandler(.download)
            return
        }

        let request = navigationAction.request
        let decision = NavigationPolicy.decide(
            url: request.url,
            isMainFrame: navigationAction.targetFrame?.isMainFrame ?? true,
            targetFrameIsNil: navigationAction.targetFrame == nil
        )

        switch decision {
        case .allow, .popup:
            decisionHandler(.allow)

        case .loadInMain:
            decisionHandler(.cancel)
            store?.webView.load(request)

        case .openExternalDirect:
            decisionHandler(.cancel)

            if let url = request.url {
                UIApplication.shared.open(url)
            }

        case .openExternalConfirm:
            decisionHandler(.cancel)

            if let url = request.url {
                store?.alert = .openExternal(url)
            }

        case .cancel:
            decisionHandler(.cancel)
        }
    }

    func webView(
        _ webView: WKWebView,
        decidePolicyFor navigationResponse: WKNavigationResponse,
        decisionHandler: @escaping (WKNavigationResponsePolicy) -> Void
    ) {
        let response = navigationResponse.response
        let contentDisposition = (response as? HTTPURLResponse)?
            .value(forHTTPHeaderField: "Content-Disposition")

        let shouldDownload = DownloadPolicy.shouldDownload(
            mimeType: response.mimeType,
            contentDisposition: contentDisposition,
            canShowMIMEType: navigationResponse.canShowMIMEType
        )

        decisionHandler(shouldDownload ? .download : .allow)
    }

    // MARK: Navigation lifecycle

    func webView(
        _ webView: WKWebView,
        didCommit navigation: WKNavigation!
    ) {
        guard let store = store, webView === store.webView else {
            return
        }

        store.hasCommitted = true
        store.errorMessage = nil
    }

    func webView(
        _ webView: WKWebView,
        didFinish navigation: WKNavigation!
    ) {
        guard let store = store, webView === store.webView else {
            return
        }

        webView.scrollView.refreshControl?.endRefreshing()
        store.errorMessage = nil
    }

    func webView(
        _ webView: WKWebView,
        didFailProvisionalNavigation navigation: WKNavigation!,
        withError error: Error
    ) {
        handleNavigationFailure(in: webView, error: error)
    }

    func webView(
        _ webView: WKWebView,
        didFail navigation: WKNavigation!,
        withError error: Error
    ) {
        handleNavigationFailure(in: webView, error: error)
    }

    private func handleNavigationFailure(
        in webView: WKWebView,
        error: Error
    ) {
        guard let store = store, webView === store.webView else {
            return
        }

        webView.scrollView.refreshControl?.endRefreshing()

        let nsError = error as NSError

        if nsError.domain == NSURLErrorDomain,
           nsError.code == NSURLErrorCancelled {
            return
        }

        // WebKit reports policy-interrupted frame loads as error 102.
        // This code is not exposed as a public WKError.Code case on iOS 16.
        if nsError.code == 102,
           nsError.domain == "WebKitErrorDomain" ||
           nsError.domain == WKErrorDomain {
            return
        }

        store.errorMessage = error.localizedDescription
    }

    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        webView.reload()
    }

    // MARK: Downloads

    func webView(
        _ webView: WKWebView,
        navigationAction: WKNavigationAction,
        didBecome download: WKDownload
    ) {
        beginDownload(download, mimeType: nil)
    }

    func webView(
        _ webView: WKWebView,
        navigationResponse: WKNavigationResponse,
        didBecome download: WKDownload
    ) {
        beginDownload(
            download,
            mimeType: navigationResponse.response.mimeType
        )
    }

    private func beginDownload(
        _ download: WKDownload,
        mimeType: String?
    ) {
        let identifier = ObjectIdentifier(download)

        downloads[identifier] = DownloadRecord(
            mimeType: mimeType,
            destinationURL: nil
        )

        download.delegate = self
        store?.isDownloading = true
    }

    func download(
        _ download: WKDownload,
        decideDestinationUsing response: URLResponse,
        suggestedFilename: String,
        completionHandler: @escaping (URL?) -> Void
    ) {
        let identifier = ObjectIdentifier(download)
        let mimeType = response.mimeType ?? downloads[identifier]?.mimeType

        let destinationURL = CommunityDownloads.shared.destinationURL(
            suggestedFilename: suggestedFilename,
            mimeType: mimeType
        )

        downloads[identifier] = DownloadRecord(
            mimeType: mimeType,
            destinationURL: destinationURL
        )

        completionHandler(destinationURL)
    }

    func downloadDidFinish(_ download: WKDownload) {
        let identifier = ObjectIdentifier(download)
        let record = downloads.removeValue(forKey: identifier)

        store?.isDownloading = !downloads.isEmpty

        guard let record = record,
              let url = record.destinationURL else {
            store?.alert = .downloadFailed
            return
        }

        let isImage = CommunityDownloads.shared.registerDownloadedFile(
            at: url,
            mimeType: record.mimeType
        )

        if isImage {
            store?.alert = .downloadedImage(url)
        } else {
            store?.shareItem = ShareItem(url: url)
        }
    }

    func download(
        _ download: WKDownload,
        didFailWithError error: Error,
        resumeData: Data?
    ) {
        let identifier = ObjectIdentifier(download)
        downloads.removeValue(forKey: identifier)

        store?.isDownloading = !downloads.isEmpty

        let nsError = error as NSError

        if nsError.domain == NSURLErrorDomain,
           nsError.code == NSURLErrorCancelled {
            return
        }

        store?.alert = .downloadFailed
    }

    // MARK: Popup windows

    func webView(
        _ webView: WKWebView,
        createWebViewWith configuration: WKWebViewConfiguration,
        for navigationAction: WKNavigationAction,
        windowFeatures: WKWindowFeatures
    ) -> WKWebView? {
        guard let store = store else {
            return nil
        }

        let decision = NavigationPolicy.decide(
            url: navigationAction.request.url,
            isMainFrame: navigationAction.targetFrame?.isMainFrame ?? true,
            targetFrameIsNil: navigationAction.targetFrame == nil
        )

        if decision == .loadInMain {
            store.webView.load(navigationAction.request)
            return nil
        }

        let child = WKWebView(frame: .zero, configuration: configuration)
        child.navigationDelegate = self
        child.uiDelegate = self
        child.allowsBackForwardNavigationGestures = true
        child.allowsLinkPreview = false
        child.scrollView.contentInsetAdjustmentBehavior = .never

        #if DEBUG
        if #available(iOS 16.4, *) {
            child.isInspectable = true
        }
        #endif

        store.popup = PopupWebView(webView: child)

        // WebKit loads the requested page into the returned child web view.
        return child
    }

    func webViewDidClose(_ webView: WKWebView) {
        if webView === store?.popup?.webView {
            store?.popup = nil
        }
    }

    // MARK: JavaScript panels

    func webView(
        _ webView: WKWebView,
        runJavaScriptAlertPanelWithMessage message: String,
        initiatedByFrame frame: WKFrameInfo,
        completionHandler: @escaping () -> Void
    ) {
        guard let presenter = topmostPresenter(for: webView) else {
            completionHandler()
            return
        }

        let completion = PanelCompletion<Void>(
            fallback: (),
            handler: { _ in completionHandler() }
        )

        let panel = UIAlertController(
            title: nil,
            message: message,
            preferredStyle: .alert
        )

        panel.addAction(UIAlertAction(
            title: L("OK"),
            style: .default
        ) { _ in
            completion.resolve(())
        })

        presenter.present(panel, animated: true)
    }

    func webView(
        _ webView: WKWebView,
        runJavaScriptConfirmPanelWithMessage message: String,
        initiatedByFrame frame: WKFrameInfo,
        completionHandler: @escaping (Bool) -> Void
    ) {
        guard let presenter = topmostPresenter(for: webView) else {
            completionHandler(false)
            return
        }

        let completion = PanelCompletion<Bool>(
            fallback: false,
            handler: completionHandler
        )

        let panel = UIAlertController(
            title: nil,
            message: message,
            preferredStyle: .alert
        )

        panel.addAction(UIAlertAction(
            title: L("Cancel"),
            style: .cancel
        ) { _ in
            completion.resolve(false)
        })

        panel.addAction(UIAlertAction(
            title: L("OK"),
            style: .default
        ) { _ in
            completion.resolve(true)
        })

        presenter.present(panel, animated: true)
    }

    func webView(
        _ webView: WKWebView,
        runJavaScriptTextInputPanelWithPrompt prompt: String,
        defaultText: String?,
        initiatedByFrame frame: WKFrameInfo,
        completionHandler: @escaping (String?) -> Void
    ) {
        guard let presenter = topmostPresenter(for: webView) else {
            completionHandler(nil)
            return
        }

        let completion = PanelCompletion<String?>(
            fallback: nil,
            handler: completionHandler
        )

        let panel = UIAlertController(
            title: nil,
            message: prompt,
            preferredStyle: .alert
        )

        panel.addTextField { textField in
            textField.text = defaultText
        }

        panel.addAction(UIAlertAction(
            title: L("Cancel"),
            style: .cancel
        ) { _ in
            completion.resolve(nil)
        })

        panel.addAction(UIAlertAction(
            title: L("OK"),
            style: .default
        ) { [weak panel] _ in
            completion.resolve(panel?.textFields?.first?.text ?? "")
        })

        presenter.present(panel, animated: true)
    }

    private func topmostPresenter(
        for webView: WKWebView
    ) -> UIViewController? {
        let window = webView.window?.windowScene?.windows.first {
            $0.isKeyWindow
        } ?? UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .filter { $0.activationState == .foregroundActive }
            .flatMap { $0.windows }
            .first { $0.isKeyWindow }

        guard var presenter = window?.rootViewController else {
            return nil
        }

        while let presented = presenter.presentedViewController {
            presenter = presented
        }

        guard presenter.viewIfLoaded?.window != nil,
              !presenter.isBeingDismissed,
              !presenter.isBeingPresented,
              !(presenter is UIAlertController) else {
            return nil
        }

        return presenter
    }
}

/// Resolves a WebKit panel exactly once, including when UIKit releases a
/// panel without invoking one of its actions.
private final class PanelCompletion<Value> {
    private let fallback: Value
    private var handler: ((Value) -> Void)?

    init(fallback: Value, handler: @escaping (Value) -> Void) {
        self.fallback = fallback
        self.handler = handler
    }

    func resolve(_ value: Value) {
        let completion = handler
        handler = nil
        completion?(value)
    }

    deinit {
        handler?(fallback)
    }
}

// MARK: - Community tab

struct CommunityView: View {
    let onOpenWalletTool: () -> Void

    @StateObject private var store = CommunityWebStore()

    var body: some View {
        ZStack {
            // The website owns the top header. The tab bar owns the bottom inset.
            WebViewRepresentable(webView: store.webView)
                .ignoresSafeArea(.container, edges: .top)

            if !store.hasCommitted && store.errorMessage == nil {
                initialLoadingOverlay
            }

            if let error = store.errorMessage {
                errorOverlay(error)
            }

            if store.isLoading && store.progress < 1 {
                loadingProgress
            }

            if store.isDownloading {
                downloadingOverlay
            }
        }
        .alert(
            Text(alertTitle),
            isPresented: alertIsPresented,
            presenting: store.alert
        ) { item in
            alertButtons(for: item)
        } message: { item in
            Text(item.message)
        }
        .sheet(item: $store.popup) { popup in
            ZStack(alignment: .topTrailing) {
                WebViewRepresentable(webView: popup.webView)
                    .ignoresSafeArea(.container, edges: .top)

                Button {
                    store.popup = nil
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.title2)
                        .foregroundStyle(.secondary)
                }
                .padding()
            }
            .presentationDetents([.large])
        }
        .sheet(item: $store.shareItem) { item in
            ActivityView(activityItems: [item.url])
        }
    }

    // MARK: Loading and error overlays

    private var initialLoadingOverlay: some View {
        ZStack {
            Color(uiColor: .systemBackground)
            ProgressView()
        }
        .ignoresSafeArea(.container, edges: .top)
    }

    private func errorOverlay(_ error: String) -> some View {
        ZStack {
            Color(uiColor: .systemBackground)
                .ignoresSafeArea(.container, edges: .top)

            VStack(spacing: 14) {
                Image(systemName: "wifi.exclamationmark")
                    .font(.system(size: 44))
                    .foregroundStyle(.secondary)

                Text(L("Can't Load Page"))
                    .font(.headline)

                Text(L("Check your connection and try again."))
                    .foregroundStyle(.secondary)

                Text(error)
                    .font(.caption)
                    .foregroundStyle(.secondary)

                Button(L("Retry")) {
                    store.retry()
                }
                .buttonStyle(.borderedProminent)
                .padding(.top, 6)
            }
            .multilineTextAlignment(.center)
            .padding(.horizontal, 32)
        }
    }

    private var loadingProgress: some View {
        VStack(spacing: 0) {
            ProgressView(value: store.progress)
                .progressViewStyle(.linear)

            Spacer()
        }
        .allowsHitTesting(false)
    }

    private var downloadingOverlay: some View {
        VStack {
            Spacer()

            HStack {
                ProgressView()
                Text(L("Downloading…"))
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(.regularMaterial, in: Capsule())
            .padding(.bottom, 12)
        }
        .allowsHitTesting(false)
    }

    // MARK: Alerts

    private var alertTitle: String {
        store.alert?.title ?? ""
    }

    private var alertIsPresented: Binding<Bool> {
        Binding(
            get: {
                store.alert != nil
            },
            set: { isPresented in
                if !isPresented {
                    store.alert = nil
                }
            }
        )
    }

    @ViewBuilder
    private func alertButtons(for item: CommunityAlert) -> some View {
        switch item {
        case .downloadedImage(let url):
            Button(L("Apply to Wallet Card")) {
                onOpenWalletTool()
            }

            Button(L("Save to Photos")) {
                saveToPhotos(url)
            }

            Button(L("Later"), role: .cancel) {}

        case .savedFile, .downloadFailed, .savedToPhotos:
            Button(L("OK")) {}

        case .photosDenied:
            Button(L("Open Settings")) {
                if let url = URL(
                    string: UIApplication.openSettingsURLString
                ) {
                    UIApplication.shared.open(url)
                }
            }

            Button(L("Cancel"), role: .cancel) {}

        case .openExternal(let url):
            Button(L("Open")) {
                UIApplication.shared.open(url)
            }

            Button(L("Cancel"), role: .cancel) {}
        }
    }

    private func saveToPhotos(_ url: URL) {
        Task {
            let result = await CommunityDownloads.shared.saveToPhotos(url)
            let nextAlert: CommunityAlert

            switch result {
            case .saved:
                nextAlert = .savedToPhotos
            case .denied:
                nextAlert = .photosDenied
            case .failed:
                nextAlert = .downloadFailed
            }

            // Allow the original alert to finish dismissing first.
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                store.alert = nextAlert
            }
        }
    }
}

// MARK: - UIKit hosts

private struct WebViewRepresentable: UIViewRepresentable {
    let webView: WKWebView

    func makeUIView(context: Context) -> WKWebView {
        // The store owns the instance; this representable only hosts it.
        webView
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {}
}

private struct ActivityView: UIViewControllerRepresentable {
    let activityItems: [Any]

    func makeUIViewController(
        context: Context
    ) -> UIActivityViewController {
        UIActivityViewController(
            activityItems: activityItems,
            applicationActivities: nil
        )
    }

    func updateUIViewController(
        _ uiViewController: UIActivityViewController,
        context: Context
    ) {}
}
