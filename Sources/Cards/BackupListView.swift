import SwiftUI

struct BackupListView: View {
    private let card: WalletCard

    @State private var backups: [BackupRecord] = []
    @State private var selectedBackup: BackupRecord?
    @State private var showRestoreDialog = false
    @State private var errorMessage: String?
    @State private var hasAccess: Bool
    @State private var showRestoreSuccess = false

    init(card: WalletCard) {
        self.card = card
        _hasAccess = State(
            initialValue: WalletCardService.shared.isAccessAvailable
        )
    }

    var body: some View {
        VStack(spacing: Tokens.Spacing.sm12) {
            if showRestoreSuccess {
                Banner(
                    "卡面已还原。",
                    kind: .success,
                    actionTitle: nil,
                    action: nil,
                    onDismiss: {
                        showRestoreSuccess = false
                    }
                )
                .padding(.horizontal, Tokens.Spacing.pageHorizontal20)
                .padding(.top, Tokens.Spacing.xs8)
            }

            if !hasAccess {
                ErrorStateView(
                    title: "无法访问钱包",
                    message: "当前签名环境无法访问钱包数据，需 TrollStore 或后续版本。",
                    retryTitle: "重新扫描",
                    retry: reloadBackups
                )
                .padding(.horizontal, Tokens.Spacing.pageHorizontal20)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if backups.isEmpty {
                EmptyStateView(
                    systemImage: "clock.arrow.circlepath",
                    title: "暂无备份",
                    message: "更换卡面时会自动备份当前卡面，以便日后还原。",
                    actionTitle: "重新加载",
                    action: reloadBackups
                )
                .padding(.horizontal, Tokens.Spacing.pageHorizontal20)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                backupList
            }
        }
        .background(Tokens.bgPrimary.ignoresSafeArea())
        .navigationTitle("备份与还原")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            reloadBackups()
        }
        .confirmationDialog(
            "还原此卡面",
            isPresented: $showRestoreDialog,
            titleVisibility: .visible,
            presenting: selectedBackup
        ) { backup in
            Button("还原此卡面", role: .destructive) {
                restore(backup)
            }

            Button("取消", role: .cancel) {
                selectedBackup = nil
            }
        } message: { backup in
            Text("将使用 \(formattedDate(backup.createdAt)) 的备份替换当前卡面。")
        }
        .alert(
            "操作失败",
            isPresented: Binding(
                get: { errorMessage != nil },
                set: { if !$0 { errorMessage = nil } }
            )
        ) {
            Button("好", role: .cancel) {
                errorMessage = nil
            }
        } message: {
            Text(errorMessage ?? "")
        }
    }

    private var backupList: some View {
        List {
            ForEach(backups) { backup in
                Button {
                    selectedBackup = backup
                    showRestoreDialog = true
                } label: {
                    backupRow(backup)
                }
                .buttonStyle(.plain)
                .listRowBackground(Tokens.bgSecondary)
                .listRowSeparatorTint(Tokens.separator)
                .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                    if !backup.isOriginal {
                        Button(role: .destructive) {
                            delete(backup)
                        } label: {
                            Label("删除", systemImage: "trash")
                        }
                    }
                }
            }
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
        .refreshable {
            reloadBackups()
        }
    }

    private func backupRow(_ backup: BackupRecord) -> some View {
        HStack(spacing: Tokens.Spacing.sm12) {
            CardFaceView(image: nil, width: 80)

            VStack(alignment: .leading, spacing: Tokens.Spacing.xs8) {
                Text(formattedDate(backup.createdAt))
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Tokens.textPrimary)
                    .lineLimit(2)

                HStack(spacing: Tokens.Spacing.xs8) {
                    Text(backup.sourceProductID != nil ? "已购卡面" : "原始")
                        .font(.footnote)
                        .foregroundStyle(Tokens.textSecondary)

                    if backup.isOriginal {
                        Label("不可删除", systemImage: "lock.fill")
                            .font(.caption2.weight(.medium))
                            .foregroundStyle(Tokens.textSecondary)
                            .padding(.horizontal, Tokens.Spacing.xs8)
                            .padding(.vertical, Tokens.Spacing.xxs4)
                            .background(
                                Tokens.bgElevated,
                                in: Capsule()
                            )
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            Image(systemName: "arrow.counterclockwise")
                .font(.subheadline.weight(.medium))
                .foregroundStyle(Tokens.interactive)
                .accessibilityHidden(true)
        }
        .padding(.vertical, Tokens.Spacing.xs8)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityHint("轻点还原此卡面")
    }

    private func formattedDate(_ date: Date) -> String {
        date.formatted(
            Date.FormatStyle()
                .locale(Locale(identifier: "zh_CN"))
                .year()
                .month(.twoDigits)
                .day(.twoDigits)
                .hour(.twoDigits(amPM: .omitted))
                .minute(.twoDigits)
        )
    }

    private func reloadBackups() {
        let service = WalletCardService.shared
        hasAccess = service.isAccessAvailable

        guard hasAccess else {
            backups = []
            return
        }

        backups = service.backups(for: card.id).sorted {
            $0.createdAt > $1.createdAt
        }
    }

    private func restore(_ backup: BackupRecord) {
        selectedBackup = nil
        showRestoreSuccess = false

        let service = WalletCardService.shared
        guard service.isAccessAvailable else {
            reloadBackups()
            return
        }

        do {
            try service.restore(backup)
            reloadBackups()
            showRestoreSuccess = true
            Haptics.success()

            NotificationCenter.default.post(
                name: .airCardWalletCardsChanged,
                object: nil
            )
        } catch {
            errorMessage = error.localizedDescription
            reloadBackups()
        }
    }

    private func delete(_ backup: BackupRecord) {
        guard !backup.isOriginal else { return }

        let service = WalletCardService.shared
        guard service.isAccessAvailable else {
            reloadBackups()
            return
        }

        do {
            try service.deleteBackup(backup)
            reloadBackups()
            Haptics.light()
        } catch {
            errorMessage = error.localizedDescription
            reloadBackups()
        }
    }
}
