import SwiftUI
import UIKit

extension Notification.Name {
    static let airCardShowPurchasedFaces = Notification.Name("AirCardNext.showPurchasedFaces")
    static let airCardWalletCardsChanged = Notification.Name("AirCardNext.walletCardsChanged")
}

struct MyCardsView: View {
    @EnvironmentObject private var router: AppRouter
    @EnvironmentObject private var session: SessionStore

    @State private var selectedSegment: Segment = .wallet
    @State private var cards: [WalletCard] = []
    @State private var loadError: String?
    @State private var hasAccess = false
    @State private var hasScanned = false
    @State private var showPurchaseHint = false

    private enum Segment: String, CaseIterable, Identifiable {
        case wallet = "Wallet Cards"
        case purchased = "Purchased"

        var id: String { rawValue }
    }

    private let columns = [
        GridItem(.flexible(), spacing: Tokens.Spacing.sm12),
        GridItem(.flexible(), spacing: Tokens.Spacing.sm12)
    ]

    var body: some View {
        NavigationStack {
            VStack(spacing: Tokens.Spacing.md16) {
                Picker("Card Face Type", selection: $selectedSegment) {
                    ForEach(Segment.allCases) { segment in
                        Text(segment.rawValue).tag(segment)
                    }
                }
                .pickerStyle(.segmented)
                .padding(.horizontal, Tokens.Spacing.pageHorizontal20)

                switch selectedSegment {
                case .wallet:
                    walletContent
                case .purchased:
                    purchasedContent
                }
            }
            .padding(.top, Tokens.Spacing.xs8)
            .background(Tokens.bgPrimary.ignoresSafeArea())
            .navigationTitle("My Cards")
            .navigationBarTitleDisplayMode(.large)
            .onAppear {
                scanCards()
            }
            .onChange(of: selectedSegment) { segment in
                if segment == .wallet {
                    showPurchaseHint = false
                    scanCards()
                }
            }
        }
        .onReceive(
            NotificationCenter.default.publisher(for: .airCardShowPurchasedFaces)
        ) { _ in
            selectedSegment = .purchased
            showPurchaseHint = true
        }
        .onReceive(
            NotificationCenter.default.publisher(for: .airCardWalletCardsChanged)
        ) { _ in
            scanCards()
        }
    }

    private var walletContent: some View {
        ScrollView {
            Group {
                if !hasScanned {
                    ProgressView()
                        .frame(maxWidth: .infinity)
                        .padding(.top, Tokens.Spacing.xxl32)
                } else if !hasAccess {
                    ErrorStateView(
                        title: "Can't Access Wallet",
                        message: "The current signing method doesn't allow access to Wallet data. TrollStore or a later version of the app is required.",
                        retryTitle: "Scan Again",
                        retry: scanCards
                    )
                    .padding(.top, Tokens.Spacing.xxl32)
                } else if let loadError {
                    ErrorStateView(
                        title: "Wallet Scan Failed",
                        message: loadError,
                        retryTitle: "Scan Again",
                        retry: scanCards
                    )
                    .padding(.top, Tokens.Spacing.xxl32)
                } else if cards.isEmpty {
                    EmptyStateView(
                        systemImage: "wallet.pass",
                        title: "No Wallet Cards",
                        message: "Add a card to Apple Wallet, then scan again.",
                        actionTitle: "Scan Again",
                        action: scanCards
                    )
                    .padding(.top, Tokens.Spacing.xxl32)
                } else {
                    LazyVStack(spacing: Tokens.Spacing.sm12) {
                        ForEach(cards) { card in
                            NavigationLink {
                                CardDetailView(card: card)
                            } label: {
                                walletCardRow(card)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
            .padding(.horizontal, Tokens.Spacing.pageHorizontal20)
            .padding(.bottom, Tokens.Spacing.xxl32)
            .frame(maxWidth: .infinity)
        }
        .refreshable {
            scanCards()
        }
    }

    private func walletCardRow(_ card: WalletCard) -> some View {
        HStack(spacing: Tokens.Spacing.sm12) {
            CardFaceView(
                image: card.thumbnail.flatMap { UIImage(data: $0) },
                width: 96
            )

            VStack(alignment: .leading, spacing: Tokens.Spacing.xxs4) {
                Text(card.displayName)
                    .font(.headline)
                    .foregroundStyle(Tokens.textPrimary)
                    .lineLimit(2)

                Text(card.subtitle)
                    .font(.subheadline)
                    .foregroundStyle(Tokens.textSecondary)
                    .lineLimit(2)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            Image(systemName: "chevron.right")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Tokens.textTertiary)
                .accessibilityHidden(true)
        }
        .padding(Tokens.Spacing.sm12)
        .background(
            Tokens.bgSecondary,
            in: RoundedRectangle(
                cornerRadius: Tokens.Radius.group,
                style: .continuous
            )
        )
        .contentShape(Rectangle())
    }

    private var purchasedContent: some View {
        ScrollView {
            VStack(spacing: Tokens.Spacing.md16) {
                if showPurchaseHint {
                    Banner(
                        "Select a purchased card face to change your card face in Wallet.",
                        kind: .info,
                        actionTitle: nil,
                        action: nil,
                        onDismiss: {
                            showPurchaseHint = false
                        }
                    )
                }

                if session.isSignedIn == nil {
                    ProgressView()
                        .frame(maxWidth: .infinity)
                        .padding(.top, Tokens.Spacing.xxl32)
                } else if session.isSignedIn != true {
                    EmptyStateView(
                        systemImage: "person.crop.circle",
                        title: "Sign In to View Purchased Card Faces",
                        message: "Sign in to the Store to view and use your purchased card faces.",
                        actionTitle: "Go to Store",
                        action: openStore
                    )
                    .padding(.top, Tokens.Spacing.xxl32)
                } else if session.purchases.isEmpty {
                    EmptyStateView(
                        systemImage: "bag",
                        title: "No Purchased Card Faces",
                        message: "You can view and use card faces here after you buy them in the Store.",
                        actionTitle: "Browse Store",
                        action: openStore
                    )
                    .padding(.top, Tokens.Spacing.xxl32)
                } else {
                    LazyVGrid(
                        columns: columns,
                        alignment: .center,
                        spacing: Tokens.Spacing.lg20
                    ) {
                        ForEach(session.purchases) { purchase in
                            Button {
                                showPurchaseHint = false
                                router.openApply(
                                    productId: purchase.productId,
                                    title: purchase.title
                                )
                            } label: {
                                purchaseTile(purchase)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
            .padding(.horizontal, Tokens.Spacing.pageHorizontal20)
            .padding(.bottom, Tokens.Spacing.xxl32)
            .frame(maxWidth: .infinity)
        }
        .refreshable {
            await session.refresh()
        }
        .task {
            if session.isSignedIn == nil {
                await session.refresh()
            }
        }
    }

    private func purchaseTile(_ purchase: Purchase) -> some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.xs8) {
            Rectangle()
                .fill(Tokens.bgSecondary)
                .aspectRatio(Tokens.cardAspect, contentMode: .fit)
                .overlay {
                    AsyncImage(url: purchase.thumbnailURL) { phase in
                        switch phase {
                        case .success(let image):
                            image
                                .resizable()
                                .scaledToFill()
                        case .empty:
                            if purchase.thumbnailURL != nil {
                                ProgressView()
                            } else {
                                purchasePlaceholder
                            }
                        case .failure:
                            purchasePlaceholder
                        @unknown default:
                            purchasePlaceholder
                        }
                    }
                }
                .clipShape(
                    RoundedRectangle(
                        cornerRadius: Tokens.Radius.thumb,
                        style: .continuous
                    )
                )

            Text(purchase.title)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Tokens.textPrimary)
                .lineLimit(2, reservesSpace: true)
                .multilineTextAlignment(.leading)

            Text(
                (Double(purchase.priceCents) / 100)
                    .formatted(
                        .currency(code: "USD")
                        .locale(Locale(identifier: "en_US"))
                    )
            )
            .font(.footnote)
            .foregroundStyle(Tokens.textSecondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
    }

    private var purchasePlaceholder: some View {
        Image(systemName: "creditcard")
            .font(.title2)
            .foregroundStyle(Tokens.textTertiary)
    }

    private func scanCards() {
        let service = WalletCardService.shared
        hasAccess = service.isAccessAvailable
        hasScanned = true
        loadError = nil

        guard hasAccess else {
            cards = []
            return
        }

        do {
            cards = try service.listCards()
        } catch {
            cards = []
            loadError = error.localizedDescription
        }
    }

    private func openStore() {
        router.selectedTab = 0
    }
}
