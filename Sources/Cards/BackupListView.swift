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
                    "Card face restored.",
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
                    title: "Can't Access Wallet",
                    message: "The current signing method doesn't allow access to Wallet data. TrollStore or a later version is required.",
                    retryTitle: "Scan Again",
                    retry: reloadBackups
                )
                .padding(.horizontal, Tokens.Spacing.pageHorizontal20)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if backups.isEmpty {
                EmptyStateView(
                    systemImage: "clock.arrow.circlepath",
                    title: "No Backups Yet",
                    message: "When you change a card face, the current one is automatically backed up so you can restore it later.",
                    actionTitle: "Reload",
                    action: reloadBackups
                )
                .padding(.horizontal, Tokens.Spacing.pageHorizontal20)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                backupList
            }
        }
        .background(Tokens.bgPrimary.ignoresSafeArea())
        .navigationTitle("Backup and Restore")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            reloadBackups()
        }
        .confirmationDialog(
            "Restore This Card Face",
            isPresented: $showRestoreDialog,
            titleVisibility: .visible,
            presenting: selectedBackup
        ) { backup in
            Button("Restore This Card Face", role: .destructive) {
                restore(backup)
            }

            Button("Cancel", role: .cancel) {
                selectedBackup = nil
            }
        } message: { backup in
            Text("The backup from \(formattedDate(backup.createdAt)) will replace the current card face.")
        }
        .alert(
            "Operation Failed",
            isPresented: Binding(
                get: { errorMessage != nil },
                set: { if !$0 { errorMessage = nil } }
            )
        ) {
            Button("OK", role: .cancel) {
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
                            Label("Delete", systemImage: "trash")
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
                    Text(backup.sourceProductID != nil ? "Purchased" : "Original")
                        .font(.footnote)
                        .foregroundStyle(Tokens.textSecondary)

                    if backup.isOriginal {
                        Label("Can't Be Deleted", systemImage: "lock.fill")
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
        .accessibilityHint("Tap to restore this card face")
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
