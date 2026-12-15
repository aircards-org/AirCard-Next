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
        case wallet = "钱包卡"
        case purchased = "已购卡面"

        var id: String { rawValue }
    }

    private let columns = [
        GridItem(.flexible(), spacing: Tokens.Spacing.sm12),
        GridItem(.flexible(), spacing: Tokens.Spacing.sm12)
    ]

    var body: some View {
        NavigationStack {
            VStack(spacing: Tokens.Spacing.md16) {
                Picker("卡面类型", selection: $selectedSegment) {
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
            .navigationTitle("我的卡面")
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
                        title: "无法访问钱包",
                        message: "当前签名环境无法访问钱包数据，需 TrollStore 或后续版本。",
                        retryTitle: "重新扫描",
                        retry: scanCards
                    )
                    .padding(.top, Tokens.Spacing.xxl32)
                } else if let loadError {
                    ErrorStateView(
                        title: "扫描钱包失败",
                        message: loadError,
                        retryTitle: "重新扫描",
                        retry: scanCards
                    )
                    .padding(.top, Tokens.Spacing.xxl32)
                } else if cards.isEmpty {
                    EmptyStateView(
                        systemImage: "wallet.pass",
                        title: "暂无钱包卡",
                        message: "请先在 Apple 钱包中添加卡片，然后重新扫描。",
                        actionTitle: "重新扫描",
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
                        "请选择一张已购卡面，继续更换钱包卡面。",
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
                        title: "登录后查看已购卡面",
                        message: "前往商城登录，即可查看和使用已购买的卡面。",
                        actionTitle: "前往商城",
                        action: openStore
                    )
                    .padding(.top, Tokens.Spacing.xxl32)
                } else if session.purchases.isEmpty {
                    EmptyStateView(
                        systemImage: "bag",
                        title: "暂无已购卡面",
                        message: "在商城购买卡面后，即可在这里查看和使用。",
                        actionTitle: "逛逛商城",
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
