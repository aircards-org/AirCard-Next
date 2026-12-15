import SwiftUI

struct LogView: View {
    @State private var logText = ""
    @State private var showingClearConfirmation = false

    var body: some View {
        Group {
            if logText.isEmpty {
                emptyState
            } else {
                logContent
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Tokens.bgPrimary)
        .navigationTitle("运行日志")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItemGroup(placement: .navigationBarTrailing) {
                ShareLink(
                    item: logText,
                    subject: Text("AirCard Next 运行日志")
                ) {
                    Label("导出", systemImage: "square.and.arrow.up")
                }
                .disabled(logText.isEmpty)
                .accessibilityLabel("导出运行日志")

                Button(role: .destructive) {
                    showingClearConfirmation = true
                } label: {
                    Label("清空", systemImage: "trash")
                }
                .disabled(logText.isEmpty)
                .accessibilityLabel("清空运行日志")
            }
        }
        .confirmationDialog(
            "清空运行日志？",
            isPresented: $showingClearConfirmation,
            titleVisibility: .visible
        ) {
            Button("清空日志", role: .destructive) {
                AppLogger.shared.clear()
                reloadLogs()
            }

            Button("取消", role: .cancel) {}
        } message: {
            Text("所有本地运行日志将被永久删除，此操作无法撤销。")
        }
        .onAppear {
            reloadLogs()
        }
    }

    private var logContent: some View {
        ScrollView {
            Text(logText)
                .font(.system(.footnote, design: .monospaced))
                .foregroundStyle(Tokens.textPrimary)
                .textSelection(.enabled)
                .multilineTextAlignment(.leading)
                .lineSpacing(Tokens.Spacing.xxs4)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, Tokens.Spacing.md16)
                .padding(.vertical, Tokens.Spacing.md16)
        }
        .refreshable {
            reloadLogs()
        }
    }

    private var emptyState: some View {
        VStack(spacing: Tokens.Spacing.sm12) {
            Image(systemName: "doc.text")
                .font(.system(size: 44, weight: .regular))
                .symbolRenderingMode(.monochrome)
                .foregroundStyle(Tokens.textTertiary)
                .accessibilityHidden(true)

            Text("暂无运行日志")
                .font(.headline)
                .foregroundStyle(Tokens.textPrimary)

            Text("应用运行过程中产生的日志将在这里显示。")
                .font(.subheadline)
                .foregroundStyle(Tokens.textSecondary)
                .multilineTextAlignment(.center)

            Button("刷新") {
                reloadLogs()
            }
            .foregroundStyle(Tokens.interactive)
            .padding(.top, Tokens.Spacing.xs8)
        }
        .padding(.horizontal, Tokens.Spacing.pageHorizontal20)
    }

    private func reloadLogs() {
        logText = AppLogger.shared.readAll()
    }
}
