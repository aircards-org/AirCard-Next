// SPDX-License-Identifier: GPL-3.0-only

import SafariServices
import SwiftUI
import WebKit
import UIKit

// MARK: - Presentation models

private enum CommunityAlert: Identifiable {
    case downloadedImage(URL, canApply: Bool)
    case savedFile(String)
    case downloadFailed
    case savedToPhotos
    case photosDenied
    case openExternal(URL)

    var id: String {
        switch self {
        case .downloadedImage(let url, _):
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
        case .downloadedImage(_, let canApply):
            return canApply ? L("Card Face Downloaded") : L("Downloaded")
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
        case .downloadedImage(_, let canApply):
            return canApply
                ? L("Apply it to a Wallet card now, or save it to Photos.")
                : L("Save it to Photos.")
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

private struct SafariItem: Identifiable {
    let id = UUID()
    let url: URL
}

/// High-frequency loading state, isolated from CommunityWebStore so
/// progress ticks only re-render the thin progress bar instead of the
/// whole Community tab (web view, overlays, alerts, sheets).
private final class CommunityLoadingState: ObservableObject {
    @Published private(set) var progress: Double = 0
    @Published private(set) var isLoading = false

    func setProgress(_ value: Double) {
        // Coalesce KVO ticks: publish only meaningful changes.
        if value == 0 || value == 1 || value < progress
            || abs(value - progress) >= 0.02 {
            progress = value
        }
    }

    func setLoading(_ value: Bool) {
        if value != isLoading {
            isLoading = value
        }
    }
}

/// Back-navigation availability, isolated like CommunityLoadingState:
/// only the floating back button observes it, so canGoBack flips
/// never re-render the whole Community tab. Changes are de-duplicated
/// before publishing (KVO can fire repeatedly during a navigation).
private final class CommunityNavigationState: ObservableObject {
    @Published private(set) var canGoBack = false

    func setCanGoBack(_ value: Bool) {
        if value != canGoBack {
            canGoBack = value
        }
    }
}

private struct ShareItem: Identifiable {
    let id = UUID()
    let url: URL
}

// MARK: - Web store

/// Main-thread-only owner of the persistent community web view and its delegates.
private final class CommunityWebStore: NSObject, ObservableObject {
    let loadingState = CommunityLoadingState()
    let navigationState = CommunityNavigationState()
    @Published var hasCommitted = false
    @Published var errorMessage: String?
    @Published var isDownloading = false
    @Published var alert: CommunityAlert?
    @Published var popup: PopupWebView?
    @Published var safariItem: SafariItem?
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
        configuration.mediaTypesRequiringUserActionForPlayback = .all
        configuration.dataDetectorTypes = []
        configuration.applicationNameForUserAgent = "AirCardNext/\(Brand.version) DeviceModel/\(Brand.deviceModelIdentifier)"

        // Downloads must always take the client path (WKDownload ->
        // apply/save sheet). The site's save-image.js prefers
        // navigator.share({files}) on touch devices, which pops the
        // system save-image sheet when the image arrives fast, but
        // falls back to an anchor download when transient activation
        // expires during a slow fetch -- two different flows for the
        // same button. Reporting file sharing as unavailable makes
        // the site take its anchor-download fallback every time.
        // Text/link sharing is untouched.
        let noFileShare = WKUserScript(
            source: """
            (() => {
              const canShare = navigator.canShare?.bind(navigator);
              if (!canShare) return;
              Object.defineProperty(navigator, 'canShare', {
                configurable: true,
                value: (data) => (data && data.files && data.files.length)
                  ? false
                  : canShare(data),
              });
            })();
            """,
            injectionTime: .atDocumentStart,
            forMainFrameOnly: false
        )
        configuration.userContentController.addUserScript(noFileShare)

        // The site fetches the high-res image first and only then
        // triggers the anchor download, so WKDownload starts near
        // the END of the wait: showing "Downloading…" from
        // didBecome-download left the tap looking dead for seconds,
        // then flashed the overlay briefly. Report the tap (and the
        // site's own busy state) to native instead, so the overlay
        // covers the whole preparation.
        configuration.userContentController.add(
            coordinator, name: "aircardDownload"
        )
        let downloadTap = WKUserScript(
            source: """
            (() => {
              const post = (state) => {
                try {
                  window.webkit.messageHandlers.aircardDownload
                    .postMessage(state);
                } catch (e) {}
              };
              document.addEventListener('click', (event) => {
                if (event.target.closest(
                  '[data-card-download], .wp-downloads button, ' +
                  '.paid-download-control button')) {
                  post('started');
                }
              }, true);
              const busyText = /Downloading|正在下载|正在下載|ダウンロード中|다운로드 중|Wird heruntergeladen|Descargando|A descarregar/;
              new MutationObserver((records) => {
                for (const record of records) {
                  const el = record.target;
                  if (record.attributeName === 'data-downloading') {
                    if (!el.hasAttribute('data-downloading')) {
                      post('ended');
                    }
                  } else if (el.getAttribute('aria-busy') === 'true'
                             && busyText.test(el.textContent || '')) {
                    post('started');
                  } else if (el.getAttribute('aria-busy') === 'false') {
                    post('ended');
                  }
                }
              }).observe(document.documentElement, {
                subtree: true,
                attributes: true,
                attributeFilter: ['aria-busy', 'data-downloading'],
              });
            })();
            """,
            injectionTime: .atDocumentStart,
            forMainFrameOnly: false
        )
        configuration.userContentController.addUserScript(downloadTap)

        webView = WKWebView(frame: .zero, configuration: configuration)

        super.init()

        coordinator.store = self
        webView.navigationDelegate = coordinator
        webView.uiDelegate = coordinator
        webView.allowsBackForwardNavigationGestures = true
        webView.allowsLinkPreview = false
        webView.scrollView.contentInsetAdjustmentBehavior = .never
        webView.underPageBackgroundColor = .systemBackground
        webView.scrollView.backgroundColor = .systemBackground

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
                self?.loadingState.setProgress(webView.estimatedProgress)
            },
            webView.observe(
                \.isLoading,
                options: [.initial, .new]
            ) { [weak self] webView, _ in
                self?.loadingState.setLoading(webView.isLoading)
            },
            webView.observe(
                \.canGoBack,
                options: [.initial, .new]
            ) { [weak self] webView, _ in
                self?.navigationState.setCanGoBack(webView.canGoBack)
            }
        ]

        NotificationCenter.default.addObserver(
            self,
            selector: #selector(memoryWarning),
            name: UIApplication.didReceiveMemoryWarningNotification,
            object: nil
        )

        if UITestSeed.seedDownloadFlow {
            webView.loadHTMLString(UITestSeed.fakeCommunityHTML,
                                   baseURL: nil)
            if UITestSeed.seedDownloading {
                isDownloading = true
            }
        } else {
            webView.load(startRequest)
        }
    }

    deinit {
        NotificationCenter.default.removeObserver(self)
    }

    /// Single popup slot: always tear the popup web view down the
    /// same way so its WebContent process can be released promptly.
    func closePopup() {
        guard let popup = popup else { return }
        self.popup = nil
        popup.webView.stopLoading()
        popup.webView.navigationDelegate = nil
        popup.webView.uiDelegate = nil
    }

    @objc private func memoryWarning() {
        // The main web view is left alone; WebKit evicts its own
        // caches under pressure. Extra web views go first.
        closePopup()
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

    func goBack() {
        if webView.canGoBack {
            webView.goBack()
        }
    }
}

// MARK: - Web coordinator

/// Main-thread-only delegate shared by the main web view and its popups.
private final class CommunityWebCoordinator: NSObject,
                                             WKNavigationDelegate,
                                             WKUIDelegate,
                                             WKDownloadDelegate,
                                             WKScriptMessageHandler {
    weak var store: CommunityWebStore?

    /// The site is still preparing a download (fetching the image)
    /// before WKDownload exists. Drives the same overlay so the
    /// tap gets immediate feedback.
    private var isPreparingDownload = false
    private var preparationClearWork: DispatchWorkItem?

    private func refreshDownloading() {
        store?.isDownloading = isPreparingDownload || !downloads.isEmpty
    }

    func userContentController(
        _ userContentController: WKUserContentController,
        didReceive message: WKScriptMessage
    ) {
        guard message.name == "aircardDownload",
              let state = message.body as? String else {
            return
        }
        if state == "started" {
            preparationClearWork?.cancel()
            isPreparingDownload = true
            refreshDownloading()
            // Safety net: never leave the overlay up if the site
            // flow dies without an 'ended' or a WKDownload.
            let work = DispatchWorkItem { [weak self] in
                self?.isPreparingDownload = false
                self?.refreshDownloading()
            }
            preparationClearWork = work
            DispatchQueue.main.asyncAfter(
                deadline: .now() + 90, execute: work
            )
        } else if state == "ended" {
            // The anchor click that starts WKDownload races this
            // signal; keep the overlay briefly so it does not
            // flicker off before the download registers. A finish
            // or failure inside the grace clears it immediately.
            preparationClearWork?.cancel()
            let work = DispatchWorkItem { [weak self] in
                self?.isPreparingDownload = false
                self?.refreshDownloading()
            }
            preparationClearWork = work
            DispatchQueue.main.asyncAfter(
                deadline: .now() + 1.5, execute: work
            )
        }
    }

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
            targetFrameIsNil: navigationAction.targetFrame == nil,
            isLinkActivated: navigationAction.navigationType == .linkActivated
        )

        switch decision {
        case .allow, .popup:
            decisionHandler(.allow)

        case .openInSafari:
            decisionHandler(.cancel)

            if webView !== store?.webView {
                // Already inside a popup: navigate it in place rather
                // than stacking a Safari sheet over the popup sheet.
                webView.load(request)
            } else if let url = request.url {
                store?.safariItem = SafariItem(url: url)
            }

        case .loadInMain:
            decisionHandler(.cancel)
            // From the main web view this is the same view; from a
            // popup, load in the popup instead of behind its sheet.
            webView.load(request)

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
        refreshDownloading()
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

        preparationClearWork?.cancel()
        isPreparingDownload = false
        refreshDownloading()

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
            // Card faces are ~1.585:1; wallpapers (portrait or Duo
            // wide) cannot be applied to a Wallet card, so they only
            // get the save-to-Photos action.
            let size = UIImage(contentsOfFile: url.path)?.size ?? .zero
            let aspect = size.height > 0 ? size.width / size.height : 0
            store?.alert = .downloadedImage(
                url,
                canApply: aspect > 1.2 && aspect < 2.0
            )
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

        preparationClearWork?.cancel()
        isPreparingDownload = false
        refreshDownloading()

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
            targetFrameIsNil: navigationAction.targetFrame == nil,
            isLinkActivated: navigationAction.navigationType == .linkActivated
        )

        if decision == .loadInMain || webView !== store.webView {
            // Never replace a presented popup with a new web view:
            // a _blank tap inside the popup navigates the popup.
            webView.load(navigationAction.request)
            return nil
        }

        if decision == .openInSafari {
            if let url = navigationAction.request.url {
                store.safariItem = SafariItem(url: url)
            }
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
            store?.closePopup()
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
    @EnvironmentObject private var model: AppModel
    @StateObject private var store = CommunityWebStore()
    @State private var applyRequest: ApplyRequest?

    private struct ApplyRequest: Identifiable {
        let id = UUID()
        let fileURL: URL
    }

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

            LoadingProgressBar(state: store.loadingState)

            if store.isDownloading {
                downloadingOverlay
            }

            FloatingBackButton(state: store.navigationState) {
                store.goBack()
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
        .sheet(item: $store.popup, onDismiss: { store.closePopup() }) { popup in
            ZStack(alignment: .topTrailing) {
                PopupWebViewRepresentable(webView: popup.webView)
                    .id(ObjectIdentifier(popup.webView))
                    .ignoresSafeArea(.container, edges: .top)

                Button {
                    store.closePopup()
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.title2)
                        .foregroundStyle(.secondary)
                }
                .padding()
            }
            .presentationDetents([.large])
        }
        .sheet(item: $store.safariItem) { item in
            SafariView(url: item.url)
                .ignoresSafeArea(.container, edges: .bottom)
        }
        .sheet(item: $store.shareItem) { item in
            ActivityView(activityItems: [item.url])
        }
        .sheet(item: $applyRequest) { request in
            ApplyDownloadedCardFaceSheet(fileURL: request.fileURL)
                .environmentObject(model)
        }
        .task {
            if UITestSeed.seedDownloaded {
                try? await Task.sleep(nanoseconds: 1_000_000_000)
                store.alert = .downloadedImage(
                    UITestSeed.fakeDownloadedImageURL(), canApply: true)
            }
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
        case .downloadedImage(let url, let canApply):
            if canApply {
                Button(L("Apply to Wallet Card")) {
                    // Independent sheet over Community: pick a card,
                    // then edit -- no tab switch to get lost in.
                    applyRequest = ApplyRequest(fileURL: url)
                }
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

/// Only this view observes the high-frequency loading state.
private struct LoadingProgressBar: View {
    @ObservedObject var state: CommunityLoadingState

    // Thin monochrome bar: black on light, white on dark
    // (Color.primary follows the color scheme), no system blue.
    var body: some View {
        GeometryReader { geo in
            if state.isLoading && state.progress < 1 {
                ZStack(alignment: .leading) {
                    Rectangle()
                        .fill(Color.primary.opacity(0.08))
                    Rectangle()
                        .fill(Color.primary)
                        .frame(width: geo.size.width * max(0.04, state.progress))
                        .animation(.easeOut(duration: 0.2), value: state.progress)
                }
                .frame(height: 2)
                .transition(.opacity)
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// "Apply to Wallet Card" flow as its own sheet over the Community
/// tab: card list first, then the crop editor for the chosen card,
/// all without switching tabs.
private struct ApplyDownloadedCardFaceSheet: View {
    let fileURL: URL

    @EnvironmentObject private var model: AppModel
    @Environment(\.dismiss) private var dismiss
    @State private var selectedCardID: String?
    @State private var applying = false
    @State private var resultMessage: String?
    @State private var resultFailed = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// List <-> editor swap. Slide plus fade normally, fade only under
    /// Reduce Motion.
    private var swapAnimation: Animation {
        reduceMotion ? .easeInOut(duration: 0.2)
                     : .spring(response: 0.38, dampingFraction: 0.9)
    }

    private var editorTransition: AnyTransition {
        reduceMotion ? .opacity : .move(edge: .trailing).combined(with: .opacity)
    }

    private var listTransition: AnyTransition {
        reduceMotion ? .opacity : .move(edge: .leading).combined(with: .opacity)
    }

    private func select(_ id: String?, animated: Bool = true) {
        if animated {
            withAnimation(swapAnimation) { selectedCardID = id }
        } else {
            selectedCardID = id
        }
    }

    private var image: UIImage? {
        UIImage(contentsOfFile: fileURL.path)
    }

    private var selectedCard: WalletCard? {
        model.cards.first { $0.id == selectedCardID }
    }

    var body: some View {
        NavigationStack {
            // ZStack so list and editor overlap while sliding instead
            // of stacking in a Group during the transition.
            ZStack {
                if let card = selectedCard, let image {
                    SkinPreviewContent(
                        card: card,
                        image: image,
                        onApply: { png in apply(png, to: card) },
                        onClose: { dismiss() },
                        onBack: { select(nil) }
                    )
                    .transition(editorTransition)
                } else {
                    cardList
                        .transition(listTransition)
                }
            }
            .overlay {
                if applying {
                    BusyOverlay(title: model.busyTitle, log: model.log)
                }
            }
        }
        .interactiveDismissDisabled(applying)
        .alert(
            Brand.name,
            isPresented: Binding(
                get: { resultMessage != nil },
                set: { if !$0 { resultMessage = nil } }
            )
        ) {
            Button(L("OK")) {
                resultMessage = nil
                if !resultFailed { dismiss() }
            }
        } message: {
            Text(resultMessage ?? "")
        }
        .task {
            let hadToScan = model.cards.isEmpty
            if hadToScan {
                await model.rescan(showSpinner: false)
            }
            // Single primary card: skip the list, straight to the
            // editor. A sole non-primary pass (ticket, key, boarding
            // pass) is never auto-selected; the user picks it
            // explicitly. Instant when cards were already loaded (no
            // list flash to animate away from); animated after a
            // visible spinner.
            if selectedCardID == nil, model.cards.count == 1,
               let only = model.cards.first, only.kind.isPrimary {
                select(only.id, animated: hadToScan)
            }
        }
    }

    private var cardList: some View {
        List {
            if let error = model.errorText {
                Section {
                    Text(error).font(.callout).foregroundStyle(.secondary)
                    Button(L("Retry")) { Task { await model.rescan() } }
                } header: {
                    Label(L("Not connected"), systemImage: "exclamationmark.triangle")
                        .foregroundStyle(.orange)
                }
            } else if model.cards.isEmpty {
                Section {
                    HStack { Spacer(); ProgressView(); Spacer() }
                }
            } else {
                Section {
                    ForEach(model.cards) { card in
                        Button {
                            select(card.id)
                        } label: {
                            HStack {
                                CardRowContent(card: card)
                                Image(systemName: "chevron.right")
                                    .font(.footnote.weight(.semibold))
                                    .foregroundStyle(.tertiary)
                            }
                        }
                        .buttonStyle(PressableRowButtonStyle())
                    }
                } header: {
                    Text(L("Choose a Card"))
                }
            }
        }
        .navigationTitle(L("Apply to Wallet Card"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Button(L("Cancel")) { dismiss() }
            }
        }
    }

    private func apply(_ png: Data, to card: WalletCard) {
        applying = true
        Task {
            await model.apply(pngData: png, to: card)
            applying = false
            let message = model.alertMessage ?? ""
            model.alertMessage = nil
            resultFailed = message.hasPrefix(L("Failed:"))
            if !resultFailed {
                CommunityDownloads.shared.discardPending()
            }
            resultMessage = message.isEmpty ? L("Done") : message
        }
    }
}

/// Floating back button: the Community tab has no native nav bar
/// (the website owns the header), so without this the only way back
/// is the edge-swipe gesture, which new users don't discover.
/// Default bottom-leading keeps it clear of the site header and
/// above the tab bar (the tab bar owns the bottom safe-area
/// inset), within thumb reach. Draggable: on release it snaps to
/// the nearest horizontal edge (edge-docking keeps it out of the
/// content's way and predictable, unlike free placement) and the
/// docked edge + vertical position persist across launches.
/// Only this view observes the navigation state.
private struct FloatingBackButton: View {
    @ObservedObject var state: CommunityNavigationState
    let action: () -> Void

    /// Docked edge: true = trailing, false = leading.
    @AppStorage("communityBackButtonTrailingEdge")
    private var trailingEdge = false
    /// Vertical center as a fraction of the container height, so
    /// the spot survives rotation / different screen sizes.
    /// Negative means "not placed yet" -> default bottom.
    @AppStorage("communityBackButtonVerticalFraction")
    private var verticalFraction = -1.0

    @State private var dragTranslation: CGSize = .zero
    @State private var isDragging = false

    private let diameter: CGFloat = 44
    private let margin: CGFloat = 16

    var body: some View {
        GeometryReader { geometry in
            if state.canGoBack {
                let docked = dockedCenter(in: geometry.size)
                let center = CGPoint(
                    x: docked.x + dragTranslation.width,
                    y: docked.y + dragTranslation.height
                )

                Image(systemName: "chevron.left")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(.primary)
                    .frame(width: diameter, height: diameter)
                    .background(.regularMaterial, in: Circle())
                    .shadow(
                        color: .black.opacity(0.18),
                        radius: 6,
                        y: 2
                    )
                    .scaleEffect(isDragging ? 1.1 : 1)
                    .position(center)
                    .transition(.opacity)
                    // Tap vs drag: the drag gesture needs 10pt of
                    // travel before it engages, so a plain tap
                    // still goes back and a drag never fires it.
                    .onTapGesture { action() }
                    .gesture(
                        DragGesture(minimumDistance: 10)
                            .onChanged { value in
                                isDragging = true
                                dragTranslation = value.translation
                            }
                            .onEnded { value in
                                let end = CGPoint(
                                    x: docked.x + value.translation.width,
                                    y: docked.y + value.translation.height
                                )
                                // Snap to the nearest horizontal
                                // edge; clamp vertically inside the
                                // safe-area container so the button
                                // never hides under the tab bar or
                                // off-screen.
                                trailingEdge =
                                    end.x > geometry.size.width / 2
                                let clampedY = min(
                                    max(end.y, margin + diameter / 2),
                                    geometry.size.height
                                        - margin - diameter / 2
                                )
                                verticalFraction =
                                    Double(clampedY / geometry.size.height)
                                withAnimation(
                                    .spring(
                                        response: 0.3,
                                        dampingFraction: 0.8
                                    )
                                ) {
                                    dragTranslation = .zero
                                    isDragging = false
                                }
                            }
                    )
                    .accessibilityLabel(L("Back"))
                    .accessibilityAddTraits(.isButton)
                    .accessibilityAction { action() }
            }
        }
        .animation(.easeInOut(duration: 0.2), value: state.canGoBack)
        // The GeometryReader fills the tab; never let it swallow
        // touches meant for the web view while hidden.
        .allowsHitTesting(state.canGoBack)
    }

    private func dockedCenter(in size: CGSize) -> CGPoint {
        let x = trailingEdge
            ? size.width - margin - diameter / 2
            : margin + diameter / 2
        let y: CGFloat
        if verticalFraction < 0 {
            y = size.height - margin - diameter / 2
        } else {
            y = min(
                max(
                    CGFloat(verticalFraction) * size.height,
                    margin + diameter / 2
                ),
                size.height - margin - diameter / 2
            )
        }
        return CGPoint(x: x, y: y)
    }
}

/// Popup host with teardown: when the sheet goes away the web view
/// stops loading immediately instead of lingering off-screen.
private struct PopupWebViewRepresentable: UIViewRepresentable {
    let webView: WKWebView

    func makeUIView(context: Context) -> WKWebView {
        webView
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {}

    static func dismantleUIView(_ uiView: WKWebView, coordinator: ()) {
        uiView.stopLoading()
    }
}

private struct SafariView: UIViewControllerRepresentable {
    let url: URL

    func makeUIViewController(
        context: Context
    ) -> SFSafariViewController {
        SFSafariViewController(url: url)
    }

    func updateUIViewController(
        _ uiViewController: SFSafariViewController,
        context: Context
    ) {}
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
