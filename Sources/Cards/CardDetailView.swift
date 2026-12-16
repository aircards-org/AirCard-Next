import SwiftUI
import PhotosUI
import UIKit

struct CardDetailView: View {
    @EnvironmentObject private var router: AppRouter
    @Environment(\.dismiss) private var dismiss

    @State private var card: WalletCard
    @State private var hasAccess: Bool
    @State private var showSourceDialog = false
    @State private var showPhotoPicker = false
    @State private var selectedPhoto: PhotosPickerItem?
    @State private var localImage: UIImage?
    @State private var showLocalFlow = false
    @State private var showBackups = false
    @State private var isLoadingPhoto = false
    @State private var photoError: String?

    init(card: WalletCard) {
        _card = State(initialValue: card)
        _hasAccess = State(
            initialValue: WalletCardService.shared.isAccessAvailable
        )
    }

    var body: some View {
        GeometryReader { geometry in
            ScrollView {
                VStack(spacing: Tokens.Spacing.section24) {
                    CardFaceView(
                        image: card.thumbnail.flatMap { UIImage(data: $0) },
                        width: max(
                            0,
                            geometry.size.width - Tokens.Spacing.pageHorizontal20 * 2
                        )
                    )

                    VStack(spacing: Tokens.Spacing.xs8) {
                        Text(card.displayName)
                            .font(.title2.weight(.bold))
                            .foregroundStyle(Tokens.textPrimary)
                            .multilineTextAlignment(.center)

                        Text(card.subtitle)
                            .font(.subheadline)
                            .foregroundStyle(Tokens.textSecondary)
                            .multilineTextAlignment(.center)
                    }
                    .frame(maxWidth: .infinity)

                    VStack(spacing: Tokens.Spacing.sm12) {
                        PrimaryButton(
                            "Change Card Face",
                            systemImage: "photo.on.rectangle",
                            isLoading: isLoadingPhoto,
                            isDisabled: !hasAccess || isLoadingPhoto
                        ) {
                            showSourceDialog = true
                        }
                        .confirmationDialog(
                            "Choose Card Face Source",
                            isPresented: $showSourceDialog,
                            titleVisibility: .visible
                        ) {
                            Button("Purchased") {
                                openPurchasedFaces()
                            }

                            Button("Photos") {
                                showPhotoPicker = true
                            }

                            Button("Cancel", role: .cancel) {}
                        }

                        SecondaryButton(
                            "Backup and Restore",
                            systemImage: "clock.arrow.circlepath",
                            isDisabled: !hasAccess || isLoadingPhoto
                        ) {
                            showBackups = true
                        }

                        if !hasAccess {
                            Label(
                                "The current signing method doesn't allow access to Wallet data. TrollStore or a later version is required.",
                                systemImage: "info.circle"
                            )
                            .font(.footnote)
                            .foregroundStyle(Tokens.textSecondary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.top, Tokens.Spacing.xxs4)
                        }
                    }
                }
                .padding(.horizontal, Tokens.Spacing.pageHorizontal20)
                .padding(.top, Tokens.Spacing.md16)
                .padding(.bottom, Tokens.Spacing.xxl32)
                .frame(maxWidth: .infinity)
            }
        }
        .background(Tokens.bgPrimary.ignoresSafeArea())
        .navigationTitle("Card Details")
        .navigationBarTitleDisplayMode(.inline)
        .navigationDestination(isPresented: $showBackups) {
            BackupListView(card: card)
        }
        .navigationDestination(isPresented: $showLocalFlow) {
            if let localImage {
                ApplyLocalFlowView(image: localImage, card: card)
            }
        }
        .photosPicker(
            isPresented: $showPhotoPicker,
            selection: $selectedPhoto,
            matching: .images,
            photoLibrary: .shared()
        )
        .task(id: selectedPhoto) {
            guard let item = selectedPhoto else { return }
            await loadPhoto(item)
        }
        .onChange(of: showLocalFlow) { isPresented in
            if !isPresented {
                localImage = nil
                selectedPhoto = nil
                refreshCard()
                NotificationCenter.default.post(
                    name: .airCardWalletCardsChanged,
                    object: nil
                )
            }
        }
        .onAppear {
            refreshCard()
        }
        .onReceive(
            NotificationCenter.default.publisher(for: .airCardWalletCardsChanged)
        ) { _ in
            refreshCard()
        }
        .alert(
            "Unable to Load Image",
            isPresented: Binding(
                get: { photoError != nil },
                set: { if !$0 { photoError = nil } }
            )
        ) {
            Button("OK", role: .cancel) {
                photoError = nil
            }
        } message: {
            Text(photoError ?? "")
        }
    }

    private func openPurchasedFaces() {
        router.selectedTab = 1
        NotificationCenter.default.post(
            name: .airCardShowPurchasedFaces,
            object: nil
        )
        dismiss()
    }

    private func refreshCard() {
        let service = WalletCardService.shared
        hasAccess = service.isAccessAvailable

        guard hasAccess,
              let cards = try? service.listCards(),
              let updatedCard = cards.first(where: { $0.id == card.id })
        else {
            return
        }

        card = updatedCard
    }

    @MainActor
    private func loadPhoto(_ item: PhotosPickerItem) async {
        guard hasAccess else {
            selectedPhoto = nil
            return
        }

        isLoadingPhoto = true
        defer {
            isLoadingPhoto = false
        }

        do {
            let data = try await item.loadTransferable(type: Data.self)
            try Task.checkCancellation()

            guard let data, let image = UIImage(data: data) else {
                photoError = "The selected image couldn't be read. Choose another image and try again."
                selectedPhoto = nil
                return
            }

            guard WalletCardService.shared.isAccessAvailable else {
                hasAccess = false
                selectedPhoto = nil
                return
            }

            localImage = image
            showLocalFlow = true
        } catch is CancellationError {
            return
        } catch {
            guard !Task.isCancelled else { return }
            photoError = error.localizedDescription
            selectedPhoto = nil
        }
    }
}
