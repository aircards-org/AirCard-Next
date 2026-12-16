import SwiftUI
import WebKit
import UIKit
import Photos

struct StoreTabView: View {
    @EnvironmentObject private var router: AppRouter
    @StateObject private var model = StoreWebModel()

    var body: some View {
        VStack(spacing: 0) {
            navigationBar

            ZStack(alignment: .topLeading) {
                HairlineDivider()

                if model.isLoading {
                    GeometryReader { geometry in
                        Rectangle()
                            .fill(Tokens.interactive)
                            .frame(
                                width: geometry.size.width
                                    * CGFloat(max(0.02, min(model.progress, 1)))
                            )
                    }
                    .animation(.easeOut(duration: 0.2), value: model.progress)
                }
            }
            .frame(height: 2)

            ZStack(alignment: .top) {
                StoreWebContainer(webView: model.webView)

                if let error = model.loadError {
                    Tokens.bgPrimary
                        .ignoresSafeArea(edges: .bottom)

                    ErrorStateView(
                        title: "Unable to Load Store",
                        message: error,
                        retryTitle: "Retry",
                        onRetry: {
                            model.retry()
                        },
                        secondaryTitle: "Go to My Cards",
                        onSecondary: {
                            openMyCards()
                        }
                    )
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .padding(.horizontal, Tokens.space24)
                }

                if let message = model.banner {
                    Banner(
                        message: message,
                        actionTitle: model.bannerPurchase == nil
                            ? nil
                            : "Apply Now",
                        action: model.bannerPurchase.map { purchase in
                            {
                                model.dismissBanner()
                                router.openApply(
                                    productId: purchase.productId,
                                    title: purchase.title
                                )
                            }
                        },
                        dismiss: {
                            model.dismissBanner()
                        }
                    )
                    .padding(.horizontal, Tokens.space16)
                    .padding(.top, Tokens.space12)
                    .transition(
                        .move(edge: .top).combined(with: .opacity)
                    )
                    .zIndex(2)
                }

                if model.isPreparingDelivery {
                    ZStack {
                        Color.black.opacity(0.15)
                            .ignoresSafeArea(edges: .bottom)

                        VStack(spacing: Tokens.space12) {
                            ProgressView()
                                .tint(Tokens.interactive)

                            Text("Getting card face…")
                                .font(.subheadline)
                                .foregroundStyle(Tokens.textPrimary)
                        }
                        .padding(Tokens.space24)
                        .background(
                            Tokens.bgElevated,
                            in: RoundedRectangle(
                                cornerRadius: Tokens.radiusSheet,
                                style: .continuous
                            )
                        )
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .zIndex(3)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .background(Tokens.bgPrimary)
        .toolbar(.hidden, for: .navigationBar)
        .animation(.easeInOut(duration: 0.2), value: model.banner)
        .onAppear {
            model.start()
        }
        .sheet(
            isPresented: checkoutPresented,
            onDismiss: {
                model.checkoutURL = nil
            }
        ) {
            if let url = model.checkoutURL {
                CheckoutSheet(
                    url: url,
                    onFinish: { returnURL in
                        model.finishCheckout(returnURL: returnURL)
                    },
                    onClose: {
                        model.checkoutURL = nil
                    }
                )
                .presentationDragIndicator(.hidden)
            }
        }
        .sheet(item: $model.shareItem) { item in
            StoreActivityView(items: [item.fileURL]) {
                model.removeSharedFile(item)
            }
        }
        .confirmationDialog(
            "Get Card Face",
            isPresented: downloadPresented,
            titleVisibility: .visible,
            presenting: model.pendingDownload
        ) { download in
            Button("Apply to Wallet") {
                model.pendingDownload = nil
                router.openApply(
                    productId: download.productId,
                    title: download.title
                )
            }

            Button("Save to Photos") {
                model.pendingDownload = nil
                model.prepareDelivery(download, action: .save)
            }

            Button("Share") {
                model.pendingDownload = nil
                model.prepareDelivery(download, action: .share)
            }

            Button("Cancel", role: .cancel) {
                model.pendingDownload = nil
            }
        } message: { download in
            Text(download.title)
        }
    }

    private var navigationBar: some View {
        HStack(spacing: Tokens.space4) {
            Button {
                model.goBack()
            } label: {
                Image(systemName: "chevron.left")
                    .font(.system(size: 18, weight: .semibold))
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .foregroundStyle(
                model.canGoBack
                    ? Tokens.interactive
                    : Tokens.textTertiary
            )
            .disabled(!model.canGoBack)
            .accessibilityLabel("Back")

            Text(model.title)
                .font(.headline)
                .foregroundStyle(Tokens.textPrimary)
                .lineLimit(1)
                .truncationMode(.tail)
                .frame(maxWidth: .infinity, alignment: .leading)

            if let purchase = model.currentPurchase {
                Button("Apply") {
                    Haptics.light()
                    router.openApply(
                        productId: purchase.productId,
                        title: purchase.title
                    )
                }
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Tokens.primaryButtonFG)
                .padding(.horizontal, Tokens.space12)
                .padding(.vertical, Tokens.space8)
                .background(
                    Tokens.primaryButtonBG,
                    in: RoundedRectangle(
                        cornerRadius: Tokens.radiusButton,
                        style: .continuous
                    )
                )
                .accessibilityLabel("Apply \(purchase.title)")
            }

            Menu {
                Button {
                    model.reload()
                } label: {
                    Label("Refresh", systemImage: "arrow.clockwise")
                }

                Button {
                    model.goForward()
                } label: {
                    Label("Forward", systemImage: "chevron.right")
                }
                .disabled(!model.canGoForward)

                Divider()

                Button {
                    model.openInSafari()
                } label: {
                    Label("Open in Safari", systemImage: "safari")
                }
                .disabled(model.currentURL == nil)

                Button {
                    model.copyLink()
                } label: {
                    Label("Copy Link", systemImage: "doc.on.doc")
                }
                .disabled(model.currentURL == nil)

                Divider()

                Button {
                    model.goHome()
                } label: {
                    Label("Home", systemImage: "house")
                }
            } label: {
                Image(systemName: "ellipsis")
                    .font(.system(size: 19, weight: .semibold))
                    .foregroundStyle(Tokens.interactive)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel("More Actions")
        }
        .padding(.horizontal, Tokens.space8)
        .frame(minHeight: 52)
        .background(Tokens.bgElevated)
    }

    private var checkoutPresented: Binding<Bool> {
        Binding(
            get: {
                model.checkoutURL != nil
            },
            set: { presented in
                if !presented {
                    model.checkoutURL = nil
                }
            }
        )
    }

    private var downloadPresented: Binding<Bool> {
        Binding(
            get: {
                model.pendingDownload != nil
            },
            set: { presented in
                if !presented {
                    model.pendingDownload = nil
                }
            }
        )
    }

    private func openMyCards() {
        StoreTabSelection.selectCards(&router.selectedTab)
    }
}

private enum StoreTabSelection {
    static func selectCards<T>(_ selection: inout T) {
        if let index = 1 as? T {
            selection = index
            return
        }

        if let type = T.self as? any CaseIterable.Type {
            let cases = type.allCases

            for value in cases {
                let name = String(describing: value).lowercased()

                if [
                    "cards",
                    "mycards",
                    "library",
                    "collection",
                    "wallet",
                    "purchases",
                    "cardfaces"
                ].contains(name),
                   let tab = value as? T {
                    selection = tab
                    return
                }
            }

            var index = 0
            for value in cases {
                if index == 1 {
                    if let tab = value as? T {
                        selection = tab
                    }
                    return
                }
                index += 1
            }
        }

        if let value = "cards" as? T {
            selection = value
        }
    }
}

private struct StoreWebContainer: UIViewRepresentable {
    let webView: WKWebView

    func makeUIView(context: Context) -> WKWebView {
        webView
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {}
}

private struct StoreActivityView: UIViewControllerRepresentable {
    let items: [Any]
    let onComplete: () -> Void

    func makeUIViewController(
        context: Context
    ) -> UIActivityViewController {
        let controller = UIActivityViewController(
            activityItems: items,
            applicationActivities: nil
        )

        controller.completionWithItemsHandler = { _, _, _, _ in
            DispatchQueue.main.async {
                onComplete()
            }
        }

        return controller
    }

    func updateUIViewController(
        _ uiViewController: UIActivityViewController,
        context: Context
    ) {}
}

@MainActor
final class StoreWebModel: NSObject, ObservableObject {
    struct Purchase: Decodable, Identifiable {
        let productId: String
        let title: String
        let state: String
        let paidAt: String?
        let createdAt: String?

        var id: String {
            productId
        }

        var isPurchased: Bool {
            switch state.lowercased() {
            case "paid", "completed", "succeeded", "fulfilled",
                 "active", "purchased", "success":
                return true

            case "refunded", "cancelled", "canceled", "failed",
                 "pending", "expired", "revoked":
                return false

            default:
                return paidAt != nil
            }
        }

        private enum CodingKeys: String, CodingKey {
            case productId = "product_id"
            case title
            case state
            case paidAt = "paid_at"
            case createdAt = "created_at"
        }

        init(from decoder: Decoder) throws {
            let container = try decoder.container(keyedBy: CodingKeys.self)

            if let id = try? container.decode(
                String.self,
                forKey: .productId
            ) {
                productId = id
            } else {
                productId = String(
                    try container.decode(Int.self, forKey: .productId)
                )
            }

            title = try container.decodeIfPresent(
                String.self,
                forKey: .title
            ) ?? "Card Face"

            state = try container.decodeIfPresent(
                String.self,
                forKey: .state
            ) ?? ""

            paidAt = try? container.decode(String.self, forKey: .paidAt)
            createdAt = try? container.decode(
                String.self,
                forKey: .createdAt
            )
        }
    }

    struct Download {
        let productId: String
        let title: String
    }

    struct ShareItem: Identifiable {
        let id = UUID()
        let fileURL: URL
    }

    enum DeliveryAction {
        case save
        case share
    }

    let webView: WKWebView

    @Published private(set) var canGoBack = false
    @Published private(set) var canGoForward = false
    @Published private(set) var title = "Store"
    @Published private(set) var progress = 0.0
    @Published private(set) var isLoading = false
    @Published private(set) var loadError: String?
    @Published private(set) var currentURL: URL?
    @Published private(set) var currentPurchase: Purchase?
    @Published private(set) var bannerPurchase: Purchase?
    @Published private(set) var isPreparingDelivery = false

    @Published var checkoutURL: URL?
    @Published var banner: String?
    @Published var pendingDownload: Download?
    @Published var shareItem: ShareItem?

    private let session: StoreSession
    private let client: CommerceClient
    private let refreshControl = UIRefreshControl()

    private var observations: [NSKeyValueObservation] = []
    private var didStart = false
    private var failedURL: URL?
    private var checkoutSnapshot: Set<String>?
    private var checkoutProductId: String?
    private var checkoutRefreshTask: Task<Void, Never>?
    private var sessionRefreshTask: Task<Void, Never>?
    private var deliveryTask: Task<Void, Never>?
    private var bannerTask: Task<Void, Never>?
    private var interceptedDownloadURL: URL?
    private var lastCommittedURL: URL?

    private static var homeURL: URL {
        let language = Locale.current.language.languageCode?.identifier
        let locale = language == "zh" ? "zh-CN" : "en"
        return URL(string: "https://aircards.org/\(locale)/")!
    }

    override init() {
        let configuration = WKWebViewConfiguration()
        configuration.websiteDataStore = .default()
        configuration.defaultWebpagePreferences.allowsContentJavaScript = true
        configuration.preferences.javaScriptCanOpenWindowsAutomatically = true

        let webView = WKWebView(
            frame: .zero,
            configuration: configuration
        )

        let client = CommerceClient(
            cookieStore: configuration.websiteDataStore.httpCookieStore
        )

        self.webView = webView
        self.client = client
        self.session = StoreSession(client: client)

        super.init()

        webView.navigationDelegate = self
        webView.uiDelegate = self
        webView.allowsBackForwardNavigationGestures = true
        webView.isOpaque = false
        webView.backgroundColor = UIColor(Tokens.bgPrimary)
        webView.scrollView.backgroundColor = UIColor(Tokens.bgPrimary)
        webView.scrollView.keyboardDismissMode = .interactive
        webView.scrollView.alwaysBounceVertical = true

        refreshControl.tintColor = UIColor(Tokens.interactive)
        refreshControl.addTarget(
            self,
            action: #selector(pullToRefresh),
            for: .valueChanged
        )

        webView.scrollView.refreshControl = refreshControl

        observeWebView()
    }

    deinit {
        checkoutRefreshTask?.cancel()
        sessionRefreshTask?.cancel()
        deliveryTask?.cancel()
        bannerTask?.cancel()
        observations.forEach { $0.invalidate() }
    }

    func start() {
        guard !didStart else {
            refreshPurchases()
            return
        }

        didStart = true
        load(Self.homeURL)
        refreshPurchases()
    }

    func goBack() {
        guard webView.canGoBack else {
            return
        }

        clearError()
        webView.goBack()
    }

    func goForward() {
        guard webView.canGoForward else {
            return
        }

        clearError()
        webView.goForward()
    }

    func reload() {
        clearError()

        if webView.url == nil {
            load(Self.homeURL)
        } else {
            webView.reload()
        }

        refreshPurchases()
    }

    func retry() {
        let target = failedURL ?? webView.url ?? Self.homeURL
        load(target)
    }

    func goHome() {
        load(Self.homeURL)
    }

    func openInSafari() {
        guard let url = currentURL,
              url.scheme?.lowercased() == "https"
                || url.scheme?.lowercased() == "http" else {
            return
        }

        UIApplication.shared.open(url, options: [:])
    }

    func copyLink() {
        guard let url = currentURL else {
            return
        }

        UIPasteboard.general.url = url
        Haptics.light()
        showBanner("Link copied")
    }

    func dismissBanner() {
        bannerTask?.cancel()
        bannerTask = nil
        banner = nil
        bannerPurchase = nil
    }

    func finishCheckout(returnURL: URL) {
        guard NavigationPolicy.isStoreURL(returnURL) else {
            checkoutURL = nil
            showBanner("Invalid payment return URL")
            return
        }

        let previousIDs = checkoutSnapshot
        let expectedProductId = checkoutProductId

        checkoutURL = nil
        checkoutSnapshot = nil
        checkoutProductId = nil

        sessionRefreshTask?.cancel()
        checkoutRefreshTask?.cancel()

        load(returnURL)

        checkoutRefreshTask = Task { [weak self] in
            guard let self else {
                return
            }

            defer {
                self.checkoutRefreshTask = nil
            }

            let delays: [UInt64] = [
                0,
                1_000_000_000,
                2_000_000_000,
                4_000_000_000,
                6_000_000_000
            ]

            var didRefresh = false

            for delay in delays {
                guard !Task.isCancelled else {
                    return
                }

                if delay > 0 {
                    do {
                        try await Task.sleep(nanoseconds: delay)
                    } catch {
                        return
                    }
                }

                do {
                    let purchases = try await self.session.refresh()

                    guard !Task.isCancelled else {
                        return
                    }

                    didRefresh = true
                    self.updateCurrentPurchase()

                    guard let previousIDs else {
                        continue
                    }

                    let newPurchases = purchases.filter {
                        !previousIDs.contains($0.productId)
                    }

                    let purchase = newPurchases.first {
                        $0.productId == expectedProductId
                    } ?? newPurchases.sorted {
                        ($0.paidAt ?? $0.createdAt ?? "")
                            > ($1.paidAt ?? $1.createdAt ?? "")
                    }.first

                    if let purchase {
                        Haptics.success()
                        self.showBanner(
                            "Purchase successful",
                            purchase: purchase,
                            autoDismiss: false
                        )
                        return
                    }
                } catch {
                    if Task.isCancelled {
                        return
                    }
                }
            }

            if !didRefresh {
                self.showBanner("Unable to sync purchases. Refresh again later.")
            }
        }
    }

    func prepareDelivery(
        _ download: Download,
        action: DeliveryAction
    ) {
        guard !isPreparingDelivery else {
            return
        }

        isPreparingDelivery = true
        deliveryTask?.cancel()

        deliveryTask = Task { [weak self] in
            guard let self else {
                return
            }

            defer {
                self.isPreparingDelivery = false
                self.deliveryTask = nil
            }

            do {
                let data = try await self.client.downloadDelivery(
                    productId: download.productId
                )

                try Task.checkCancellation()

                guard UIImage(data: data) != nil else {
                    throw StoreError.invalidImage
                }

                switch action {
                case .save:
                    try await self.saveToPhotos(data)
                    try Task.checkCancellation()

                    Haptics.success()
                    self.showBanner("Saved to Photos")

                case .share:
                    let fileURL = try self.makeShareFile(
                        data: data,
                        title: download.title
                    )

                    guard !Task.isCancelled else {
                        try? FileManager.default.removeItem(at: fileURL)
                        return
                    }

                    self.shareItem = ShareItem(fileURL: fileURL)
                }
            } catch is CancellationError {
                return
            } catch {
                self.showBanner(self.message(for: error))
            }
        }
    }

    func removeSharedFile(_ item: ShareItem) {
        try? FileManager.default.removeItem(at: item.fileURL)

        if shareItem?.id == item.id {
            shareItem = nil
        }
    }

    @objc
    private func pullToRefresh() {
        reload()
    }

    private func observeWebView() {
        observations = [
            webView.observe(
                \.canGoBack,
                options: [.initial, .new]
            ) { [weak self] webView, _ in
                let value = webView.canGoBack

                Task { @MainActor [weak self] in
                    self?.canGoBack = value
                }
            },

            webView.observe(
                \.canGoForward,
                options: [.initial, .new]
            ) { [weak self] webView, _ in
                let value = webView.canGoForward

                Task { @MainActor [weak self] in
                    self?.canGoForward = value
                }
            },

            webView.observe(
                \.title,
                options: [.initial, .new]
            ) { [weak self] webView, _ in
                let value = webView.title?
                    .trimmingCharacters(in: .whitespacesAndNewlines)

                Task { @MainActor [weak self] in
                    self?.title = value?.isEmpty == false
                        ? (value ?? "Store")
                        : "Store"
                }
            },

            webView.observe(
                \.estimatedProgress,
                options: [.initial, .new]
            ) { [weak self] webView, _ in
                let value = webView.estimatedProgress

                Task { @MainActor [weak self] in
                    self?.progress = value
                }
            },

            webView.observe(
                \.isLoading,
                options: [.initial, .new]
            ) { [weak self] webView, _ in
                let value = webView.isLoading

                Task { @MainActor [weak self] in
                    self?.isLoading = value

                    if !value {
                        self?.refreshControl.endRefreshing()
                    }
                }
            },

            webView.observe(
                \.url,
                options: [.initial, .new]
            ) { [weak self] webView, _ in
                let url = webView.url

                Task { @MainActor [weak self] in
                    guard let self else {
                        return
                    }

                    if let url,
                       NavigationPolicy.downloadProductId(from: url) == nil,
                       !NavigationPolicy.isCheckoutURL(url) {
                        self.currentURL = url
                        self.updateCurrentPurchase()
                    }
                }
            }
        ]
    }

    private func load(_ url: URL) {
        clearError()
        interceptedDownloadURL = nil

        var request = URLRequest(url: url)
        request.timeoutInterval = 30
        webView.load(request)
    }

    private func clearError() {
        loadError = nil
        failedURL = nil
    }

    private func refreshPurchases() {
        guard checkoutRefreshTask == nil else {
            return
        }

        sessionRefreshTask?.cancel()

        sessionRefreshTask = Task { [weak self] in
            guard let self else {
                return
            }

            do {
                _ = try await self.session.refresh()

                guard !Task.isCancelled else {
                    return
                }

                self.updateCurrentPurchase()
            } catch {
                if !Task.isCancelled {
                    self.updateCurrentPurchase()
                }
            }
        }
    }

    private func updateCurrentPurchase() {
        guard let url = currentURL,
              let productId = NavigationPolicy.productId(from: url) else {
            currentPurchase = nil
            return
        }

        currentPurchase = session.purchases.first {
            $0.productId == productId
        }
    }

    private func beginCheckout(_ url: URL) {
        guard checkoutURL == nil else {
            return
        }

        refreshControl.endRefreshing()
        clearError()

        checkoutSnapshot = session.hasLoaded
            ? Set(session.purchases.map(\.productId))
            : nil

        checkoutProductId = currentURL.flatMap {
            NavigationPolicy.productId(from: $0)
        }

        checkoutURL = url

        if checkoutSnapshot == nil {
            sessionRefreshTask?.cancel()

            sessionRefreshTask = Task { [weak self] in
                guard let self else {
                    return
                }

                do {
                    let purchases = try await self.session.refresh()

                    guard !Task.isCancelled,
                          self.checkoutURL == url else {
                        return
                    }

                    self.checkoutSnapshot = Set(
                        purchases.map(\.productId)
                    )
                    self.updateCurrentPurchase()
                } catch {
                    return
                }
            }
        }
    }

    private func presentDownload(
        productId: String,
        url: URL
    ) {
        guard pendingDownload == nil, !isPreparingDelivery else {
            return
        }

        interceptedDownloadURL = url
        refreshControl.endRefreshing()

        let purchase = session.purchases.first {
            $0.productId == productId
        }

        let fallbackTitle = title == "Store" ? "Card Face" : title

        pendingDownload = Download(
            productId: productId,
            title: purchase?.title ?? fallbackTitle
        )

        if let lastCommittedURL {
            currentURL = lastCommittedURL
            updateCurrentPurchase()
        }
    }

    private func showBanner(
        _ message: String,
        purchase: Purchase? = nil,
        autoDismiss: Bool = true
    ) {
        bannerTask?.cancel()
        bannerPurchase = purchase
        banner = message

        guard autoDismiss else {
            return
        }

        bannerTask = Task { [weak self] in
            do {
                try await Task.sleep(nanoseconds: 3_000_000_000)
            } catch {
                return
            }

            guard !Task.isCancelled else {
                return
            }

            self?.dismissBanner()
        }
    }

    private func handleNavigationError(_ error: Error) {
        refreshControl.endRefreshing()

        let nsError = error as NSError

        if nsError.domain == NSURLErrorDomain,
           nsError.code == NSURLErrorCancelled {
            return
        }

        if nsError.domain == WKError.errorDomain,
           nsError.code == 102 /* WKErrorFrameLoadInterruptedByPolicyChange */ {
            return
        }

        let failingURL = nsError.userInfo[
            NSURLErrorFailingURLErrorKey
        ] as? URL

        if let failingURL,
           failingURL == interceptedDownloadURL {
            return
        }

        if let failingURL,
           NavigationPolicy.isCheckoutURL(failingURL) {
            return
        }

        failedURL = failingURL ?? webView.url ?? Self.homeURL

        switch nsError.code {
        case NSURLErrorNotConnectedToInternet:
            loadError = "You're offline. Check your internet connection and try again."

        case NSURLErrorTimedOut:
            loadError = "The connection timed out. Try again later."

        case NSURLErrorCannotFindHost,
             NSURLErrorCannotConnectToHost,
             NSURLErrorDNSLookupFailed:
            loadError = "Unable to connect to the Store. Try again later."

        default:
            loadError = "Unable to load the page. Try again later."
        }
    }

    private func saveToPhotos(_ data: Data) async throws {
        guard Bundle.main.object(
            forInfoDictionaryKey: "NSPhotoLibraryAddUsageDescription"
        ) != nil else {
            throw StoreError.photoPermissionUnavailable
        }

        let status = await PHPhotoLibrary.requestAuthorization(for: .addOnly)

        guard status == .authorized || status == .limited else {
            throw StoreError.photoPermissionDenied
        }

        try await PHPhotoLibrary.shared().performChanges {
            let request = PHAssetCreationRequest.forAsset()
            let options = PHAssetResourceCreationOptions()
            request.addResource(
                with: .photo,
                data: data,
                options: options
            )
        }
    }

    private func makeShareFile(
        data: Data,
        title: String
    ) throws -> URL {
        let invalidCharacters = CharacterSet(
            charactersIn: "/\\?%*|\"<>:\n\r"
        )

        let sanitizedTitle = title
            .components(separatedBy: invalidCharacters)
            .joined(separator: "_")
            .trimmingCharacters(in: .whitespacesAndNewlines)

        let name = sanitizedTitle.isEmpty
            ? "AirCard"
            : String(sanitizedTitle.prefix(60))

        let fileExtension: String

        if data.starts(with: [0x89, 0x50, 0x4E, 0x47]) {
            fileExtension = "png"
        } else if data.starts(with: [0xFF, 0xD8, 0xFF]) {
            fileExtension = "jpg"
        } else if data.starts(with: [0x47, 0x49, 0x46]) {
            fileExtension = "gif"
        } else if data.count >= 12,
                  String(data: data[8..<12], encoding: .ascii) == "WEBP" {
            fileExtension = "webp"
        } else {
            guard let image = UIImage(data: data),
                  let pngData = image.pngData() else {
                throw StoreError.invalidImage
            }

            let fileURL = FileManager.default.temporaryDirectory
                .appendingPathComponent(
                    "\(name)-\(UUID().uuidString.prefix(8))"
                )
                .appendingPathExtension("png")

            try pngData.write(to: fileURL, options: .atomic)
            return fileURL
        }

        let fileURL = FileManager.default.temporaryDirectory
            .appendingPathComponent(
                "\(name)-\(UUID().uuidString.prefix(8))"
            )
            .appendingPathExtension(fileExtension)

        try data.write(to: fileURL, options: .atomic)
        return fileURL
    }

    private func message(for error: Error) -> String {
        if let storeError = error as? StoreError {
            return storeError.localizedDescription
        }

        if let urlError = error as? URLError {
            switch urlError.code {
            case .notConnectedToInternet:
                return "You're offline. Check your internet connection."

            case .timedOut:
                return "The request timed out. Try again later."

            default:
                return "The network request failed. Try again later."
            }
        }

        return "The operation failed. Try again later."
    }
}

extension StoreWebModel: WKNavigationDelegate {
    func webView(
        _ webView: WKWebView,
        decidePolicyFor navigationAction: WKNavigationAction,
        decisionHandler: @escaping (WKNavigationActionPolicy) -> Void
    ) {
        guard let url = navigationAction.request.url else {
            decisionHandler(.cancel)
            return
        }

        let isMainFrame = navigationAction.targetFrame?.isMainFrame ?? true

        switch NavigationPolicy.route(
            url: url,
            isMainFrame: isMainFrame
        ) {
        case .allow:
            decisionHandler(.allow)

        case .checkout:
            decisionHandler(.cancel)
            beginCheckout(url)

        case .external:
            decisionHandler(.cancel)
            UIApplication.shared.open(url, options: [:])

        case .cancel:
            decisionHandler(.cancel)
        }
    }

    func webView(
        _ webView: WKWebView,
        decidePolicyFor navigationResponse: WKNavigationResponse,
        decisionHandler: @escaping (WKNavigationResponsePolicy) -> Void
    ) {
        guard let url = navigationResponse.response.url else {
            decisionHandler(.allow)
            return
        }

        if let productId = NavigationPolicy.downloadProductId(from: url) {
            decisionHandler(.cancel)
            presentDownload(productId: productId, url: url)
            return
        }

        if navigationResponse.isForMainFrame,
           NavigationPolicy.isCheckoutURL(url) {
            decisionHandler(.cancel)
            beginCheckout(url)
            return
        }

        if navigationResponse.isForMainFrame,
           let response = navigationResponse.response as? HTTPURLResponse,
           response.statusCode >= 500 {
            decisionHandler(.cancel)

            failedURL = url
            loadError = "The Store is temporarily unavailable. Try again later."
            refreshControl.endRefreshing()
            return
        }

        if navigationResponse.isForMainFrame,
           !navigationResponse.canShowMIMEType {
            decisionHandler(.cancel)
            refreshControl.endRefreshing()
            showBanner("This file type isn't supported yet.")
            return
        }

        decisionHandler(.allow)
    }

    func webView(
        _ webView: WKWebView,
        didStartProvisionalNavigation navigation: WKNavigation!
    ) {
        clearError()
        interceptedDownloadURL = nil
    }

    func webView(
        _ webView: WKWebView,
        didCommit navigation: WKNavigation!
    ) {
        guard let url = webView.url,
              NavigationPolicy.downloadProductId(from: url) == nil,
              !NavigationPolicy.isCheckoutURL(url) else {
            return
        }

        lastCommittedURL = url
        currentURL = url
        updateCurrentPurchase()
    }

    func webView(
        _ webView: WKWebView,
        didFinish navigation: WKNavigation!
    ) {
        refreshControl.endRefreshing()
        clearError()

        if let url = webView.url,
           NavigationPolicy.downloadProductId(from: url) == nil,
           !NavigationPolicy.isCheckoutURL(url) {
            lastCommittedURL = url
            currentURL = url
        }

        updateCurrentPurchase()

        if let url = webView.url,
           NavigationPolicy.isStoreURL(url),
           checkoutURL == nil {
            refreshPurchases()
        }
    }

    func webView(
        _ webView: WKWebView,
        didFail navigation: WKNavigation!,
        withError error: Error
    ) {
        handleNavigationError(error)
    }

    func webView(
        _ webView: WKWebView,
        didFailProvisionalNavigation navigation: WKNavigation!,
        withError error: Error
    ) {
        handleNavigationError(error)
    }

    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        refreshControl.endRefreshing()

        if webView.url != nil {
            webView.reload()
        } else {
            load(Self.homeURL)
        }
    }
}

extension StoreWebModel: WKUIDelegate {
    func webView(
        _ webView: WKWebView,
        createWebViewWith configuration: WKWebViewConfiguration,
        for navigationAction: WKNavigationAction,
        windowFeatures: WKWindowFeatures
    ) -> WKWebView? {
        guard navigationAction.targetFrame == nil,
              let url = navigationAction.request.url else {
            return nil
        }

        switch NavigationPolicy.route(
            url: url,
            isMainFrame: true
        ) {
        case .allow:
            webView.load(navigationAction.request)

        case .checkout:
            beginCheckout(url)

        case .external:
            UIApplication.shared.open(url, options: [:])

        case .cancel:
            break
        }

        return nil
    }
}

private extension StoreWebModel {
    enum NavigationPolicy {
        enum Route {
            case allow
            case checkout
            case external
            case cancel
        }

        static func route(
            url: URL,
            isMainFrame: Bool
        ) -> Route {
            guard let scheme = url.scheme?.lowercased() else {
                return .cancel
            }

            switch scheme {
            case "https":
                if isMainFrame, isCheckoutURL(url) {
                    return .checkout
                }

                return .allow

            case "http":
                return .allow

            case "about", "blob", "data":
                return .allow

            case "javascript", "file":
                return .cancel

            default:
                return isMainFrame ? .external : .cancel
            }
        }

        static func isStoreURL(_ url: URL) -> Bool {
            guard url.scheme?.lowercased() == "https",
                  let host = url.host?.lowercased() else {
                return false
            }

            return host == "aircards.org"
                || host.hasSuffix(".aircards.org")
        }

        static func isCheckoutURL(_ url: URL) -> Bool {
            url.scheme?.lowercased() == "https"
                && url.host?.lowercased() == "checkout.stripe.com"
        }

        static func productId(from url: URL) -> String? {
            guard isStoreURL(url),
                  downloadProductId(from: url) == nil else {
                return nil
            }

            let components = url.pathComponents.filter {
                $0 != "/" && !$0.isEmpty
            }

            let markers: Set<String> = [
                "products",
                "product",
                "cards",
                "card",
                "p"
            ]

            if let index = components.lastIndex(where: {
                markers.contains($0.lowercased())
            }),
               components.indices.contains(index + 1) {
                let id = components[index + 1]

                if validProductId(id) {
                    return id
                }
            }

            let queryItems = URLComponents(
                url: url,
                resolvingAgainstBaseURL: false
            )?.queryItems ?? []

            return queryItems.first {
                ["product_id", "productId"].contains($0.name)
                    && validProductId($0.value ?? "")
            }?.value
        }

        static func downloadProductId(from url: URL) -> String? {
            guard isStoreURL(url) else {
                return nil
            }

            let components = url.pathComponents.filter {
                $0 != "/" && !$0.isEmpty
            }

            guard components.count == 5,
                  components[0] == "api",
                  components[1] == "commerce",
                  components[2] == "products",
                  components[4] == "download",
                  validProductId(components[3]) else {
                return nil
            }

            return components[3]
        }

        static func validProductId(_ id: String) -> Bool {
            !id.isEmpty
                && id != "."
                && id != ".."
                && !id.contains("/")
                && !id.contains("\\")
                && id.count <= 256
        }
    }

    @MainActor
    final class StoreSession {
        private let client: CommerceClient

        private(set) var purchases: [Purchase] = []
        private(set) var hasLoaded = false

        init(client: CommerceClient) {
            self.client = client
        }

        @discardableResult
        func refresh() async throws -> [Purchase] {
            do {
                let result = try await client.fetchPurchases()
                try Task.checkCancellation()

                purchases = result.filter(\.isPurchased)
                hasLoaded = true

                return purchases
            } catch StoreError.unauthorized {
                try Task.checkCancellation()

                purchases = []
                hasLoaded = true

                return []
            }
        }
    }

    @MainActor
    final class CommerceClient {
        private struct PurchasesResponse: Decodable {
            let purchases: [Purchase]
        }

        private struct DeliveryResponse: Decodable {
            let url: String
        }

        private let cookieStore: WKHTTPCookieStore
        private let baseURL = URL(string: "https://aircards.org")!

        init(cookieStore: WKHTTPCookieStore) {
            self.cookieStore = cookieStore
        }

        func fetchPurchases() async throws -> [Purchase] {
            let url = baseURL
                .appendingPathComponent("api")
                .appendingPathComponent("commerce")
                .appendingPathComponent("me")

            let (data, _) = try await request(
                url,
                accept: "application/json"
            )

            let response = try JSONDecoder().decode(
                PurchasesResponse.self,
                from: data
            )

            return response.purchases
        }

        func downloadDelivery(productId: String) async throws -> Data {
            guard NavigationPolicy.validProductId(productId) else {
                throw StoreError.invalidProduct
            }

            let url = baseURL
                .appendingPathComponent("api")
                .appendingPathComponent("commerce")
                .appendingPathComponent("products")
                .appendingPathComponent(productId)
                .appendingPathComponent("download")

            return try await deliveryData(from: url, remainingHops: 4)
        }

        private func deliveryData(
            from url: URL,
            remainingHops: Int
        ) async throws -> Data {
            guard remainingHops > 0,
                  url.scheme?.lowercased() == "https",
                  url.host != nil else {
                throw StoreError.invalidDelivery
            }

            let (data, response) = try await request(
                url,
                accept: "image/*, application/json, application/octet-stream"
            )

            try Task.checkCancellation()

            let mimeType = response.mimeType?.lowercased() ?? ""

            if mimeType.contains("json")
                || data.first == 0x7B {
                guard let delivery = try? JSONDecoder().decode(
                    DeliveryResponse.self,
                    from: data
                ),
                      let nextURL = URL(
                        string: delivery.url,
                        relativeTo: response.url ?? url
                      )?.absoluteURL,
                      nextURL.scheme?.lowercased() == "https",
                      nextURL != url else {
                    throw StoreError.invalidDelivery
                }

                return try await deliveryData(
                    from: nextURL,
                    remainingHops: remainingHops - 1
                )
            }

            guard !data.isEmpty,
                  !mimeType.contains("text/html"),
                  data.count <= 80 * 1024 * 1024 else {
                throw StoreError.invalidDelivery
            }

            return data
        }

        private func request(
            _ url: URL,
            accept: String
        ) async throws -> (Data, HTTPURLResponse) {
            let configuration = URLSessionConfiguration.ephemeral
            configuration.requestCachePolicy = .reloadIgnoringLocalCacheData
            configuration.timeoutIntervalForRequest = 30
            configuration.timeoutIntervalForResource = 90
            configuration.httpShouldSetCookies = true
            configuration.httpCookieAcceptPolicy = .always

            let cookies: [HTTPCookie] = await withCheckedContinuation {
                continuation in
                cookieStore.getAllCookies { cookies in
                    continuation.resume(returning: cookies)
                }
            }

            try Task.checkCancellation()

            let storage = configuration.httpCookieStorage

            for cookie in cookies {
                let domain = cookie.domain
                    .lowercased()
                    .trimmingCharacters(
                        in: CharacterSet(charactersIn: ".")
                    )

                if domain == "aircards.org"
                    || domain.hasSuffix(".aircards.org") {
                    storage?.setCookie(cookie)
                }
            }

            let networkSession = URLSession(configuration: configuration)

            defer {
                networkSession.finishTasksAndInvalidate()
            }

            var request = URLRequest(url: url)
            request.httpMethod = "GET"
            request.httpShouldHandleCookies = true
            request.setValue(accept, forHTTPHeaderField: "Accept")

            let (data, response) = try await networkSession.data(for: request)

            try Task.checkCancellation()

            guard let httpResponse = response as? HTTPURLResponse,
                  httpResponse.url?.scheme?.lowercased() == "https" else {
                throw StoreError.invalidResponse
            }

            if let responseURL = httpResponse.url,
               NavigationPolicy.isStoreURL(responseURL) {
                let headers = httpResponse.allHeaderFields.reduce(
                    into: [String: String]()
                ) { result, entry in
                    if let key = entry.key as? String,
                       let value = entry.value as? String {
                        result[key] = value
                    }
                }

                let responseCookies = HTTPCookie.cookies(
                    withResponseHeaderFields: headers,
                    for: responseURL
                )

                for cookie in responseCookies {
                    await withCheckedContinuation {
                        (continuation: CheckedContinuation<Void, Never>) in
                        cookieStore.setCookie(cookie) {
                            continuation.resume()
                        }
                    }
                }
            }

            switch httpResponse.statusCode {
            case 200..<300:
                return (data, httpResponse)

            case 401:
                throw StoreError.unauthorized

            case 403:
                throw StoreError.forbidden

            case 404:
                throw StoreError.notFound

            default:
                throw StoreError.invalidResponse
            }
        }
    }

    enum StoreError: LocalizedError {
        case unauthorized
        case forbidden
        case notFound
        case invalidProduct
        case invalidResponse
        case invalidDelivery
        case invalidImage
        case photoPermissionDenied
        case photoPermissionUnavailable

        var errorDescription: String? {
            switch self {
            case .unauthorized:
                return "Your session has expired. Sign in again."

            case .forbidden:
                return "You don't have access to this card face. Check your purchase status."

            case .notFound:
                return "Card face not found. Try again later."

            case .invalidProduct:
                return "Invalid product information."

            case .invalidResponse:
                return "The server returned an invalid response. Try again later."

            case .invalidDelivery:
                return "Unable to download the card face. Try again later."

            case .invalidImage:
                return "The card face image format is invalid."

            case .photoPermissionDenied:
                return "Allow AirCard to add photos in Settings."

            case .photoPermissionUnavailable:
                return "This version doesn't support saving to Photos."
            }
        }
    }
}
