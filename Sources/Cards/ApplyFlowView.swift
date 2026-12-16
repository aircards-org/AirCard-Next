import SwiftUI
import UIKit
import Photos

struct ApplyFlowView: View {
    private let request: ApplyRequest

    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var router: AppRouter
    @EnvironmentObject private var session: SessionStore

    init(request: ApplyRequest) {
        self.request = request
    }

    var body: some View {
        CardApplyWorkflow(
            productID: request.productId,
            title: request.title,
            initialImage: nil,
            initialCard: nil,
            onClose: { dismiss() }
        )
        .environmentObject(router)
        .environmentObject(session)
    }
}

struct CardApplyWorkflow: View {
    private enum Step: Equatable {
        case loadingImage
        case selectCard
        case adjust
        case confirm
        case running
        case done
        case failed(String)
    }

    private enum AdjustmentMode: String, CaseIterable, Identifiable {
        case fill = "Fill"
        case fit = "Fit"

        var id: String { rawValue }
    }

    private enum RunningStage: Int, CaseIterable, Identifiable {
        case backup
        case write
        case refresh

        var id: Int { rawValue }

        var title: String {
            switch self {
            case .backup:
                return "Back Up Original Card Face"
            case .write:
                return "Write New Card Face"
            case .refresh:
                return "Refresh Wallet"
            }
        }
    }

    private enum FlowError: LocalizedError {
        case invalidImage
        case missingCard
        case missingProduct

        var errorDescription: String? {
            switch self {
            case .invalidImage:
                return "Unable to read the card face image. Try again later."
            case .missingCard:
                return "The selected card couldn't be found. Select a card again."
            case .missingProduct:
                return "Card face information is missing. Close this screen and try again."
            }
        }
    }

    private let productID: String?
    private let title: String
    private let isLocal: Bool
    private let onClose: () -> Void

    @State private var step: Step
    @State private var sourceImage: UIImage?
    @State private var adjustedImage: UIImage?
    @State private var cards: [WalletCard] = []
    @State private var selectedCard: WalletCard?
    @State private var selectedIndex: Int?
    @State private var accessAvailable = false
    @State private var cardListError: String?
    @State private var downloadError: String?
    @State private var adjustmentMode: AdjustmentMode = .fill
    @State private var completedStages: Set<Int> = []
    @State private var activeStage: RunningStage = .backup
    @State private var isSaving = false
    @State private var saveMessage: String?
    @State private var saveSucceeded = false
    @State private var albumWriter = CardApplyAlbumWriter()
    @State private var hasStarted = false
    @State private var operationTask: Task<Void, Never>?

    init(
        productID: String?,
        title: String,
        initialImage: UIImage?,
        initialCard: WalletCard?,
        onClose: @escaping () -> Void
    ) {
        self.productID = productID
        self.title = title
        self.isLocal = initialImage != nil
        self.onClose = onClose

        _sourceImage = State(initialValue: initialImage)
        _selectedCard = State(initialValue: initialCard)
        _step = State(
            initialValue: initialImage == nil ? .loadingImage : .adjust
        )
    }

    var body: some View {
        NavigationStack {
            ZStack {
                Tokens.bgPrimary.ignoresSafeArea()

                content
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .navigationTitle(navigationTitle)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                if canGoBack {
                    ToolbarItem(placement: .navigationBarLeading) {
                        Button {
                            goBack()
                        } label: {
                            Label("Back", systemImage: "chevron.left")
                        }
                        .foregroundStyle(Tokens.interactive)
                    }
                }

                if step != .running && step != .done {
                    ToolbarItem(placement: .navigationBarTrailing) {
                        Button("Close") {
                            close()
                        }
                        .foregroundStyle(Tokens.interactive)
                        .disabled(isSaving)
                    }
                }
            }
        }
        .interactiveDismissDisabled(step == .running || isSaving)
        .onAppear {
            guard !hasStarted else { return }
            hasStarted = true

            if isLocal {
                updateAdjustedImage()
            } else {
                startDownload()
            }
        }
        .onDisappear {
            if step != .running {
                operationTask?.cancel()
            }
        }
    }

    @ViewBuilder
    private var content: some View {
        switch step {
        case .loadingImage:
            loadingView

        case .selectCard:
            selectionView

        case .adjust:
            adjustmentView

        case .confirm:
            confirmationView

        case .running:
            runningView

        case .done:
            completionView

        case .failed(let message):
            failureView(message)
        }
    }

    private var navigationTitle: String {
        switch step {
        case .loadingImage:
            return "Get Card Face"
        case .selectCard:
            return "Select Card"
        case .adjust:
            return "Adjust Card Face"
        case .confirm:
            return "Confirm Changes"
        case .running:
            return "Applying Card Face"
        case .done:
            return "Card Face Applied"
        case .failed:
            return "Unable to Apply Card Face"
        }
    }

    private var canGoBack: Bool {
        switch step {
        case .adjust:
            return !isLocal
        case .confirm:
            return true
        default:
            return false
        }
    }

    private var hasSelectableCards: Bool {
        accessAvailable && !cards.isEmpty && cardListError == nil
    }

    private var isLowResolution: Bool {
        guard let sourceImage else { return false }
        return CardApplyImageRenderer.orientedPixelSize(
            of: sourceImage
        ).width < 1536
    }

    // MARK: - Download

    private var loadingView: some View {
        VStack(spacing: Tokens.Spacing.xl24) {
            Spacer()

            if let downloadError {
                Image(systemName: "exclamationmark.icloud")
                    .font(.system(size: 48, weight: .regular))
                    .foregroundStyle(Tokens.textSecondary)

                VStack(spacing: Tokens.Spacing.xs8) {
                    Text("Unable to Download Card Face")
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(Tokens.textPrimary)

                    Text(downloadError)
                        .font(.subheadline)
                        .foregroundStyle(Tokens.textSecondary)
                        .multilineTextAlignment(.center)
                }

                VStack(spacing: Tokens.Spacing.sm12) {
                    PrimaryButton("Retry", systemImage: "arrow.clockwise") {
                        startDownload()
                    }

                    SecondaryButton("Close") {
                        close()
                    }
                }
            } else {
                ProgressView()
                    .controlSize(.large)
                    .tint(Tokens.interactive)

                VStack(spacing: Tokens.Spacing.xs8) {
                    Text("Downloading Card Face")
                        .font(.headline)
                        .foregroundStyle(Tokens.textPrimary)

                    Text(title)
                        .font(.subheadline)
                        .foregroundStyle(Tokens.textSecondary)
                        .multilineTextAlignment(.center)
                }
            }

            Spacer()
        }
        .padding(.horizontal, Tokens.Spacing.pageHorizontal20)
    }

    // MARK: - Card Selection

    private var selectionView: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: Tokens.Spacing.section24) {
                    if hasSelectableCards {
                        VStack(alignment: .leading, spacing: Tokens.Spacing.xs8) {
                            Text("Select a Card to Customize")
                                .font(.headline)
                                .foregroundStyle(Tokens.textPrimary)

                            Text("Only the selected card's appearance will change. The original card face will be backed up automatically.")
                                .font(.subheadline)
                                .foregroundStyle(Tokens.textSecondary)
                        }

                        VStack(spacing: 0) {
                            ForEach(cards.indices, id: \.self) { index in
                                cardRow(cards[index], index: index)

                                if index < cards.count - 1 {
                                    HairlineDivider()
                                        .padding(.leading, Tokens.Spacing.md16)
                                }
                            }
                        }
                        .background(Tokens.bgElevated)
                        .clipShape(
                            RoundedRectangle(
                                cornerRadius: Tokens.Radius.group,
                                style: .continuous
                            )
                        )
                    } else {
                        unavailableCardView
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, Tokens.Spacing.pageHorizontal20)
                .padding(.vertical, Tokens.Spacing.xl24)
            }

            bottomBar {
                if hasSelectableCards {
                    PrimaryButton(
                        "Next",
                        isDisabled: selectedCard == nil
                    ) {
                        guard selectedCard != nil else { return }
                        updateAdjustedImage()
                        step = .adjust
                    }
                } else {
                    SecondaryButton(
                        "Save to Photos",
                        systemImage: "square.and.arrow.down",
                        isLoading: isSaving,
                        isDisabled: sourceImage == nil || isSaving
                    ) {
                        saveToAlbum()
                    }
                }
            }
        }
    }

    private func cardRow(_ card: WalletCard, index: Int) -> some View {
        let isSelected = selectedIndex == index

        return Button {
            selectedIndex = index
            selectedCard = card
            Haptics.light()
        } label: {
            HStack(spacing: Tokens.Spacing.sm12) {
                CardFaceView(image: card.thumbnail.flatMap(UIImage.init(data:)), width: 88)
                    .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: Tokens.Spacing.xxs4) {
                    Text("Wallet Card \(index + 1)")
                        .font(.body.weight(.medium))
                        .foregroundStyle(Tokens.textPrimary)

                    Text(isSelected ? "Selected" : "Tap to Select")
                        .font(.caption)
                        .foregroundStyle(
                            isSelected
                                ? Tokens.interactive
                                : Tokens.textSecondary
                        )
                }

                Spacer(minLength: Tokens.Spacing.xs8)

                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .font(.title3)
                    .foregroundStyle(
                        isSelected
                            ? Tokens.interactive
                            : Tokens.textTertiary
                    )
            }
            .padding(Tokens.Spacing.md16)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private var unavailableCardView: some View {
        VStack(spacing: Tokens.Spacing.lg20) {
            if let sourceImage {
                imagePreview(sourceImage)
            }

            Image(systemName: accessAvailable ? "wallet.pass" : "lock.circle")
                .font(.system(size: 40))
                .foregroundStyle(Tokens.textSecondary)
                .padding(.top, Tokens.Spacing.sm12)

            VStack(spacing: Tokens.Spacing.xs8) {
                Text(unavailableTitle)
                    .font(.headline)
                    .foregroundStyle(Tokens.textPrimary)

                Text(unavailableMessage)
                    .font(.subheadline)
                    .foregroundStyle(Tokens.textSecondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }

            if cardListError != nil {
                Button("Reload Cards") {
                    loadCards()
                }
                .foregroundStyle(Tokens.interactive)
            }

            if let saveMessage {
                HStack(alignment: .top, spacing: Tokens.Spacing.xs8) {
                    Image(
                        systemName: saveSucceeded
                            ? "checkmark.circle.fill"
                            : "exclamationmark.circle"
                    )

                    Text(saveMessage)
                        .font(.subheadline)
                }
                .foregroundStyle(
                    saveSucceeded ? Tokens.interactive : Tokens.destructive
                )
                .multilineTextAlignment(.center)
                .padding(Tokens.Spacing.md16)
                .frame(maxWidth: .infinity)
                .background(Tokens.bgSecondary)
                .clipShape(
                    RoundedRectangle(
                        cornerRadius: Tokens.Radius.group,
                        style: .continuous
                    )
                )
            }
        }
        .frame(maxWidth: .infinity)
    }

    private var unavailableTitle: String {
        if !accessAvailable {
            return "Wallet Temporarily Unavailable"
        }
        if cardListError != nil {
            return "Unable to Load Cards"
        }
        return "No Cards Available"
    }

    private var unavailableMessage: String {
        if !accessAvailable {
            return "Your device or system configuration doesn't support changing card faces directly in Wallet. You can still save the card face to Photos."
        }
        if let cardListError {
            return "\(cardListError)\nYou can also save the card face to Photos for now."
        }
        return "No cards in Wallet support changing card faces. Add a card to Wallet or save the card face to Photos."
    }

    // MARK: - Card Face Adjustment

    private var adjustmentView: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: Tokens.Spacing.section24) {
                    VStack(alignment: .leading, spacing: Tokens.Spacing.sm12) {
                        Text("Card Face Preview")
                            .font(.headline)
                            .foregroundStyle(Tokens.textPrimary)

                        imagePreview(adjustedImage)

                        Text("Card Face Size: 1536 × 969")
                            .font(.caption)
                            .foregroundStyle(Tokens.textTertiary)
                            .frame(maxWidth: .infinity, alignment: .center)
                    }

                    VStack(alignment: .leading, spacing: Tokens.Spacing.sm12) {
                        Text("Display Mode")
                            .font(.headline)
                            .foregroundStyle(Tokens.textPrimary)

                        Picker("Display Mode", selection: $adjustmentMode) {
                            ForEach(AdjustmentMode.allCases) { mode in
                                Text(mode.rawValue)
                                    .tag(mode)
                            }
                        }
                        .pickerStyle(.segmented)
                        .onChange(of: adjustmentMode) { _ in
                            updateAdjustedImage()
                        }

                        Text(
                            adjustmentMode == .fill
                                ? "The image fills the entire card face. Anything beyond the edges is cropped."
                                : "The entire image is shown. Empty space is filled with black."
                        )
                        .font(.subheadline)
                        .foregroundStyle(Tokens.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                    }

                    if isLowResolution {
                        informationRow(
                            systemImage: "exclamationmark.triangle",
                            message: "The image may appear blurry due to its low resolution."
                        )
                    }
                }
                .padding(.horizontal, Tokens.Spacing.pageHorizontal20)
                .padding(.vertical, Tokens.Spacing.xl24)
            }

            bottomBar {
                PrimaryButton(
                    "Next",
                    isDisabled: adjustedImage == nil
                ) {
                    guard adjustedImage != nil else { return }
                    step = .confirm
                }
            }
        }
    }

    // MARK: - Confirmation

    private var confirmationView: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: Tokens.Spacing.section24) {
                    comparisonSection(
                        title: "Current Card Face",
                        image: selectedCard?.thumbnail.flatMap(UIImage.init(data:))
                    )

                    comparisonSection(
                        title: "New Card Face",
                        image: adjustedImage
                    )

                    informationRow(
                        systemImage: "clock.arrow.circlepath",
                        message: "The original card face will be backed up automatically before the new one is applied. You can restore it later from your backups."
                    )
                }
                .padding(.horizontal, Tokens.Spacing.pageHorizontal20)
                .padding(.vertical, Tokens.Spacing.xl24)
            }

            bottomBar {
                PrimaryButton(
                    "Apply to Wallet",
                    systemImage: "wallet.pass",
                    isDisabled: selectedCard == nil || adjustedImage == nil
                ) {
                    startApplying()
                }
            }
        }
    }

    private func comparisonSection(
        title: String,
        image: UIImage?
    ) -> some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.sm12) {
            Text(title)
                .font(.headline)
                .foregroundStyle(Tokens.textPrimary)

            imagePreview(image)
        }
    }

    // MARK: - Applying Card Face

    private var runningView: some View {
        VStack(spacing: Tokens.Spacing.xxl32) {
            Spacer()

            VStack(spacing: Tokens.Spacing.md16) {
                ProgressView()
                    .controlSize(.large)
                    .tint(Tokens.interactive)

                Text("Applying Card Face")
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(Tokens.textPrimary)

                Text("Keep the app open and in the foreground until the process is complete.")
                    .font(.subheadline)
                    .foregroundStyle(Tokens.textSecondary)
                    .multilineTextAlignment(.center)
            }

            VStack(spacing: 0) {
                ForEach(RunningStage.allCases) { stage in
                    runningStageRow(stage)

                    if stage != .refresh {
                        HairlineDivider()
                            .padding(.leading, Tokens.Spacing.md16)
                    }
                }
            }
            .background(Tokens.bgElevated)
            .clipShape(
                RoundedRectangle(
                    cornerRadius: Tokens.Radius.group,
                    style: .continuous
                )
            )

            Spacer()
        }
        .padding(.horizontal, Tokens.Spacing.pageHorizontal20)
    }

    private func runningStageRow(_ stage: RunningStage) -> some View {
        let completed = completedStages.contains(stage.rawValue)
        let active = !completed && activeStage == stage

        return HStack(spacing: Tokens.Spacing.sm12) {
            Group {
                if completed {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(Tokens.interactive)
                } else if active {
                    ProgressView()
                        .tint(Tokens.interactive)
                        .controlSize(.small)
                } else {
                    Image(systemName: "circle")
                        .foregroundStyle(Tokens.textTertiary)
                }
            }
            .frame(width: 24, height: 24)

            Text(stage.title)
                .font(.body)
                .foregroundStyle(
                    completed || active
                        ? Tokens.textPrimary
                        : Tokens.textSecondary
                )

            Spacer()

            Text(completed ? "Completed" : active ? "In Progress" : "Waiting")
                .font(.caption)
                .foregroundStyle(
                    completed ? Tokens.interactive : Tokens.textSecondary
                )
        }
        .padding(Tokens.Spacing.md16)
        .accessibilityElement(children: .combine)
    }

    // MARK: - Completion and Failure

    private var completionView: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(spacing: Tokens.Spacing.xl24) {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 64, weight: .regular))
                        .foregroundStyle(Tokens.interactive)
                        .padding(.top, Tokens.Spacing.xxl32)

                    VStack(spacing: Tokens.Spacing.xs8) {
                        Text("Applied")
                            .font(.title2.weight(.semibold))
                            .foregroundStyle(Tokens.textPrimary)

                        Text("The new card face has been applied to Wallet. The original card face was backed up automatically.")
                            .font(.subheadline)
                            .foregroundStyle(Tokens.textSecondary)
                            .multilineTextAlignment(.center)
                    }

                    imagePreview(adjustedImage)
                }
                .padding(.horizontal, Tokens.Spacing.pageHorizontal20)
                .padding(.vertical, Tokens.Spacing.xl24)
            }

            bottomBar {
                PrimaryButton("Done") {
                    close()
                }

                SecondaryButton("Open Wallet", systemImage: "wallet.pass") {
                    openWallet()
                }
            }
        }
    }

    private func failureView(_ message: String) -> some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(spacing: Tokens.Spacing.xl24) {
                    Image(systemName: "exclamationmark.circle")
                        .font(.system(size: 60, weight: .regular))
                        .foregroundStyle(Tokens.destructive)
                        .padding(.top, Tokens.Spacing.xxl32)

                    VStack(spacing: Tokens.Spacing.sm12) {
                        Text("Unable to Apply Card Face")
                            .font(.title2.weight(.semibold))
                            .foregroundStyle(Tokens.textPrimary)

                        Text(message)
                            .font(.body)
                            .foregroundStyle(Tokens.textSecondary)
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    informationRow(
                        systemImage: "doc.text.magnifyingglass",
                        message: "For troubleshooting details, go to Settings > Logs."
                    )
                }
                .padding(.horizontal, Tokens.Spacing.pageHorizontal20)
                .padding(.vertical, Tokens.Spacing.xl24)
            }

            bottomBar {
                PrimaryButton("Close") {
                    close()
                }
            }
        }
    }

    // MARK: - Shared Components

    private func imagePreview(_ image: UIImage?) -> some View {
        GeometryReader { geometry in
            CardFaceView(image: image, width: geometry.size.width)
                .frame(
                    width: geometry.size.width,
                    height: geometry.size.width / CGFloat(Tokens.cardAspect)
                )
        }
        .aspectRatio(CGFloat(Tokens.cardAspect), contentMode: .fit)
        .accessibilityLabel(image == nil ? "Card Face Preview Unavailable" : "Card Face Preview")
    }

    private func informationRow(
        systemImage: String,
        message: String
    ) -> some View {
        HStack(alignment: .top, spacing: Tokens.Spacing.sm12) {
            Image(systemName: systemImage)
                .font(.body)
                .foregroundStyle(Tokens.interactive)
                .accessibilityHidden(true)

            Text(message)
                .font(.subheadline)
                .foregroundStyle(Tokens.textSecondary)
                .fixedSize(horizontal: false, vertical: true)

            Spacer(minLength: 0)
        }
        .padding(Tokens.Spacing.md16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Tokens.bgSecondary)
        .clipShape(
            RoundedRectangle(
                cornerRadius: Tokens.Radius.group,
                style: .continuous
            )
        )
    }

    private func bottomBar<Content: View>(
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(spacing: 0) {
            HairlineDivider()

            VStack(spacing: Tokens.Spacing.sm12) {
                content()
            }
            .padding(.horizontal, Tokens.Spacing.pageHorizontal20)
            .padding(.vertical, Tokens.Spacing.md16)
        }
        .background(Tokens.bgPrimary)
    }

    // MARK: - Flow Control

    @MainActor
    private func startDownload() {
        operationTask?.cancel()
        downloadError = nil
        step = .loadingImage

        operationTask = Task { @MainActor in
            do {
                guard let productID else {
                    throw FlowError.missingProduct
                }

                let data = try await CommerceClient.shared.downloadDelivery(
                    productId: productID
                )

                try Task.checkCancellation()

                guard let image = UIImage(data: data),
                      image.size.width > 0,
                      image.size.height > 0 else {
                    throw FlowError.invalidImage
                }

                sourceImage = image
                loadCards()
                step = .selectCard
            } catch is CancellationError {
                return
            } catch {
                guard !Task.isCancelled else { return }
                downloadError = error.localizedDescription
            }
        }
    }

    @MainActor
    private func loadCards() {
        selectedCard = nil
        selectedIndex = nil
        cards = []
        cardListError = nil

        let service = WalletCardService.shared
        accessAvailable = service.isAccessAvailable

        guard accessAvailable else { return }

        do {
            cards = try service.listCards()
        } catch {
            cardListError = error.localizedDescription
        }
    }

    @MainActor
    private func updateAdjustedImage() {
        guard let sourceImage else {
            adjustedImage = nil
            step = .failed(FlowError.invalidImage.localizedDescription)
            return
        }

        adjustedImage = CardApplyImageRenderer.render(
            sourceImage,
            fit: adjustmentMode == .fit
        )

        if adjustedImage == nil {
            step = .failed(FlowError.invalidImage.localizedDescription)
        }
    }

    @MainActor
    private func startApplying() {
        guard step == .confirm else { return }

        guard let selectedCard else {
            step = .failed(FlowError.missingCard.localizedDescription)
            return
        }

        guard let adjustedImage else {
            step = .failed(FlowError.invalidImage.localizedDescription)
            return
        }

        operationTask?.cancel()
        completedStages = []
        activeStage = .backup
        step = .running

        operationTask = Task { @MainActor in
            do {
                await Task.yield()

                let service = WalletCardService.shared

                // apply performs the backup and write in sequence. Mark them as complete only after it returns successfully.
                try service.apply(
                    image: adjustedImage,
                    to: selectedCard,
                    sourceProductID: productID
                )

                completedStages.insert(RunningStage.backup.rawValue)
                activeStage = .write

                try await Task.sleep(nanoseconds: 180_000_000)

                completedStages.insert(RunningStage.write.rawValue)
                activeStage = .refresh

                try await Task.sleep(nanoseconds: 180_000_000)

                if FeatureFlags.springBoardRefresh {
                    try service.refreshSpringBoard()
                }

                completedStages.insert(RunningStage.refresh.rawValue)

                try await Task.sleep(nanoseconds: 220_000_000)

                Haptics.success()
                step = .done
            } catch {
                let message: String

                if completedStages.contains(RunningStage.write.rawValue) {
                    message = "The card face was written, but Wallet couldn't refresh. Check how the card appears in Wallet.\n\(error.localizedDescription)"
                } else {
                    message = error.localizedDescription
                }

                step = .failed(message)
            }
        }
    }

    @MainActor
    private func goBack() {
        switch step {
        case .adjust where !isLocal:
            step = .selectCard
        case .confirm:
            step = .adjust
        default:
            break
        }
    }

    @MainActor
    private func close() {
        guard step != .running, !isSaving else { return }
        operationTask?.cancel()
        onClose()
    }

    @MainActor
    private func openWallet() {
        guard let url = URL(string: "shoebox://") else { return }
        UIApplication.shared.open(url, options: [:], completionHandler: nil)
    }

    // MARK: - Save to Photos

    @MainActor
    private func saveToAlbum() {
        guard let sourceImage, !isSaving else { return }

        isSaving = true
        saveMessage = nil
        saveSucceeded = false

        operationTask = Task { @MainActor in
            let status = await PHPhotoLibrary.requestAuthorization(for: .addOnly)

            guard !Task.isCancelled else {
                isSaving = false
                return
            }

            guard status == .authorized || status == .limited else {
                isSaving = false
                saveMessage = "Unable to save the image. Allow the app to add photos in Settings."
                return
            }

            albumWriter.save(sourceImage) { error in
                isSaving = false

                if let error {
                    saveSucceeded = false
                    saveMessage = "Unable to save: \(error.localizedDescription)"
                } else {
                    saveSucceeded = true
                    saveMessage = "Saved to Photos"
                    Haptics.success()
                }
            }
        }
    }
}

// MARK: - Card Face Image Processing

private enum CardApplyImageRenderer {
    private static let targetSize = CGSize(width: 1536, height: 969)

    static func orientedPixelSize(of image: UIImage) -> CGSize {
        guard let cgImage = image.cgImage else {
            return CGSize(
                width: image.size.width * image.scale,
                height: image.size.height * image.scale
            )
        }

        let width = CGFloat(cgImage.width)
        let height = CGFloat(cgImage.height)

        switch image.imageOrientation {
        case .left, .leftMirrored, .right, .rightMirrored:
            return CGSize(width: height, height: width)
        default:
            return CGSize(width: width, height: height)
        }
    }

    static func render(_ image: UIImage, fit: Bool) -> UIImage? {
        let sourceSize = orientedPixelSize(of: image)

        guard sourceSize.width.isFinite,
              sourceSize.height.isFinite,
              sourceSize.width > 0,
              sourceSize.height > 0 else {
            return nil
        }

        let horizontalScale = targetSize.width / sourceSize.width
        let verticalScale = targetSize.height / sourceSize.height
        let scale = fit
            ? min(horizontalScale, verticalScale)
            : max(horizontalScale, verticalScale)

        let drawSize = CGSize(
            width: sourceSize.width * scale,
            height: sourceSize.height * scale
        )

        let drawRect = CGRect(
            x: (targetSize.width - drawSize.width) / 2,
            y: (targetSize.height - drawSize.height) / 2,
            width: drawSize.width,
            height: drawSize.height
        )

        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        format.preferredRange = .standard

        let renderer = UIGraphicsImageRenderer(
            size: targetSize,
            format: format
        )

        let rendered = renderer.image { context in
            let bounds = CGRect(origin: .zero, size: targetSize)

            UIColor.black.setFill()
            context.fill(bounds)
            context.cgContext.clip(to: bounds)
            context.cgContext.interpolationQuality = .high

            image.draw(in: drawRect)
        }

        return ImageNormalizer.normalized(rendered, target: targetSize)
    }
}

// MARK: - Photos Save Callback

@MainActor
private final class CardApplyAlbumWriter: NSObject {
    private var completion: ((Error?) -> Void)?

    func save(
        _ image: UIImage,
        completion: @escaping (Error?) -> Void
    ) {
        guard self.completion == nil else { return }

        self.completion = completion

        UIImageWriteToSavedPhotosAlbum(
            image,
            self,
            #selector(image(_:didFinishSavingWithError:contextInfo:)),
            nil
        )
    }

    @objc
    private func image(
        _ image: UIImage,
        didFinishSavingWithError error: Error?,
        contextInfo: UnsafeMutableRawPointer?
    ) {
        let callback = completion
        completion = nil
        callback?(error)
    }
}
