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
        case fill = "填充"
        case fit = "适应"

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
                return "备份原卡面"
            case .write:
                return "写入新卡面"
            case .refresh:
                return "刷新钱包"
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
                return "无法读取卡面图片，请稍后重试。"
            case .missingCard:
                return "未找到所选卡片，请重新选择。"
            case .missingProduct:
                return "缺少卡面信息，请关闭后重试。"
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
                            Label("上一步", systemImage: "chevron.left")
                        }
                        .foregroundStyle(Tokens.interactive)
                    }
                }

                if step != .running && step != .done {
                    ToolbarItem(placement: .navigationBarTrailing) {
                        Button("关闭") {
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
            return "获取卡面"
        case .selectCard:
            return "选择卡片"
        case .adjust:
            return "调整卡面"
        case .confirm:
            return "确认应用"
        case .running:
            return "正在应用"
        case .done:
            return "应用完成"
        case .failed:
            return "应用失败"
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

    // MARK: - 下载

    private var loadingView: some View {
        VStack(spacing: Tokens.Spacing.xl24) {
            Spacer()

            if let downloadError {
                Image(systemName: "exclamationmark.icloud")
                    .font(.system(size: 48, weight: .regular))
                    .foregroundStyle(Tokens.textSecondary)

                VStack(spacing: Tokens.Spacing.xs8) {
                    Text("卡面下载失败")
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(Tokens.textPrimary)

                    Text(downloadError)
                        .font(.subheadline)
                        .foregroundStyle(Tokens.textSecondary)
                        .multilineTextAlignment(.center)
                }

                VStack(spacing: Tokens.Spacing.sm12) {
                    PrimaryButton("重试", systemImage: "arrow.clockwise") {
                        startDownload()
                    }

                    SecondaryButton("关闭") {
                        close()
                    }
                }
            } else {
                ProgressView()
                    .controlSize(.large)
                    .tint(Tokens.interactive)

                VStack(spacing: Tokens.Spacing.xs8) {
                    Text("正在下载卡面")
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

    // MARK: - 选择卡片

    private var selectionView: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: Tokens.Spacing.section24) {
                    if hasSelectableCards {
                        VStack(alignment: .leading, spacing: Tokens.Spacing.xs8) {
                            Text("选择要更换卡面的卡片")
                                .font(.headline)
                                .foregroundStyle(Tokens.textPrimary)

                            Text("仅更换所选卡片的外观，原卡面将自动备份。")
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
                        "下一步",
                        isDisabled: selectedCard == nil
                    ) {
                        guard selectedCard != nil else { return }
                        updateAdjustedImage()
                        step = .adjust
                    }
                } else {
                    SecondaryButton(
                        "保存到相册",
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
                    Text("钱包卡片 \(index + 1)")
                        .font(.body.weight(.medium))
                        .foregroundStyle(Tokens.textPrimary)

                    Text(isSelected ? "已选择" : "轻点选择")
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
                Button("重新读取卡片") {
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
            return "暂时无法访问钱包"
        }
        if cardListError != nil {
            return "无法读取卡片"
        }
        return "暂无可用卡片"
    }

    private var unavailableMessage: String {
        if !accessAvailable {
            return "当前设备或系统环境不支持直接更换钱包卡面。你仍然可以将卡面保存到相册。"
        }
        if let cardListError {
            return "\(cardListError)\n你也可以先将卡面保存到相册。"
        }
        return "钱包中没有可更换卡面的卡片。请先在钱包中添加卡片，或将卡面保存到相册。"
    }

    // MARK: - 调整卡面

    private var adjustmentView: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: Tokens.Spacing.section24) {
                    VStack(alignment: .leading, spacing: Tokens.Spacing.sm12) {
                        Text("卡面预览")
                            .font(.headline)
                            .foregroundStyle(Tokens.textPrimary)

                        imagePreview(adjustedImage)

                        Text("卡面尺寸 1536 × 969")
                            .font(.caption)
                            .foregroundStyle(Tokens.textTertiary)
                            .frame(maxWidth: .infinity, alignment: .center)
                    }

                    VStack(alignment: .leading, spacing: Tokens.Spacing.sm12) {
                        Text("显示方式")
                            .font(.headline)
                            .foregroundStyle(Tokens.textPrimary)

                        Picker("显示方式", selection: $adjustmentMode) {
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
                                ? "铺满整个卡面，超出边缘的部分将被裁剪。"
                                : "完整显示图片，空白区域将使用黑色填充。"
                        )
                        .font(.subheadline)
                        .foregroundStyle(Tokens.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                    }

                    if isLowResolution {
                        informationRow(
                            systemImage: "exclamationmark.triangle",
                            message: "分辨率较低，可能模糊"
                        )
                    }
                }
                .padding(.horizontal, Tokens.Spacing.pageHorizontal20)
                .padding(.vertical, Tokens.Spacing.xl24)
            }

            bottomBar {
                PrimaryButton(
                    "下一步",
                    isDisabled: adjustedImage == nil
                ) {
                    guard adjustedImage != nil else { return }
                    step = .confirm
                }
            }
        }
    }

    // MARK: - 确认

    private var confirmationView: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: Tokens.Spacing.section24) {
                    comparisonSection(
                        title: "当前卡面",
                        image: selectedCard?.thumbnail.flatMap(UIImage.init(data:))
                    )

                    comparisonSection(
                        title: "新卡面",
                        image: adjustedImage
                    )

                    informationRow(
                        systemImage: "clock.arrow.circlepath",
                        message: "应用前将自动备份原卡面，之后可通过备份记录恢复。"
                    )
                }
                .padding(.horizontal, Tokens.Spacing.pageHorizontal20)
                .padding(.vertical, Tokens.Spacing.xl24)
            }

            bottomBar {
                PrimaryButton(
                    "应用到钱包",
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

    // MARK: - 正在应用

    private var runningView: some View {
        VStack(spacing: Tokens.Spacing.xxl32) {
            Spacer()

            VStack(spacing: Tokens.Spacing.md16) {
                ProgressView()
                    .controlSize(.large)
                    .tint(Tokens.interactive)

                Text("正在应用卡面")
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(Tokens.textPrimary)

                Text("请保持应用在前台，操作完成前不要关闭。")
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

            Text(completed ? "已完成" : active ? "进行中" : "等待中")
                .font(.caption)
                .foregroundStyle(
                    completed ? Tokens.interactive : Tokens.textSecondary
                )
        }
        .padding(Tokens.Spacing.md16)
        .accessibilityElement(children: .combine)
    }

    // MARK: - 完成与失败

    private var completionView: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(spacing: Tokens.Spacing.xl24) {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 64, weight: .regular))
                        .foregroundStyle(Tokens.interactive)
                        .padding(.top, Tokens.Spacing.xxl32)

                    VStack(spacing: Tokens.Spacing.xs8) {
                        Text("已应用")
                            .font(.title2.weight(.semibold))
                            .foregroundStyle(Tokens.textPrimary)

                        Text("新卡面已应用到钱包，原卡面已自动备份。")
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
                PrimaryButton("完成") {
                    close()
                }

                SecondaryButton("打开钱包", systemImage: "wallet.pass") {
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
                        Text("应用失败")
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
                        message: "如需排查问题，请前往设置中的「查看日志」检查详细记录。"
                    )
                }
                .padding(.horizontal, Tokens.Spacing.pageHorizontal20)
                .padding(.vertical, Tokens.Spacing.xl24)
            }

            bottomBar {
                PrimaryButton("关闭") {
                    close()
                }
            }
        }
    }

    // MARK: - 通用组件

    private func imagePreview(_ image: UIImage?) -> some View {
        GeometryReader { geometry in
            CardFaceView(image: image, width: geometry.size.width)
                .frame(
                    width: geometry.size.width,
                    height: geometry.size.width / CGFloat(Tokens.cardAspect)
                )
        }
        .aspectRatio(CGFloat(Tokens.cardAspect), contentMode: .fit)
        .accessibilityLabel(image == nil ? "暂无卡面预览" : "卡面预览")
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

    // MARK: - 流程控制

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

                // apply 内部依次执行备份与写入，成功返回后再标记完成。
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
                    message = "卡面已写入，但刷新钱包失败。请检查钱包中的显示状态。\n\(error.localizedDescription)"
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

    // MARK: - 保存到相册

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
                saveMessage = "无法保存图片，请在系统设置中允许添加照片。"
                return
            }

            albumWriter.save(sourceImage) { error in
                isSaving = false

                if let error {
                    saveSucceeded = false
                    saveMessage = "保存失败：\(error.localizedDescription)"
                } else {
                    saveSucceeded = true
                    saveMessage = "已保存到相册"
                    Haptics.success()
                }
            }
        }
    }
}

// MARK: - 卡面图像处理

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

// MARK: - 相册保存回调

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
