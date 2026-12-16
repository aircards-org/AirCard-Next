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
        .navigationTitle("Logs")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItemGroup(placement: .navigationBarTrailing) {
                ShareLink(
                    item: logText,
                    subject: Text("AirCard Next Logs")
                ) {
                    Label("Export", systemImage: "square.and.arrow.up")
                }
                .disabled(logText.isEmpty)
                .accessibilityLabel("Export Logs")

                Button(role: .destructive) {
                    showingClearConfirmation = true
                } label: {
                    Label("Clear", systemImage: "trash")
                }
                .disabled(logText.isEmpty)
                .accessibilityLabel("Clear Logs")
            }
        }
        .confirmationDialog(
            "Clear Logs?",
            isPresented: $showingClearConfirmation,
            titleVisibility: .visible
        ) {
            Button("Clear Logs", role: .destructive) {
                AppLogger.shared.clear()
                reloadLogs()
            }

            Button("Cancel", role: .cancel) {}
        } message: {
            Text("All local logs will be permanently deleted. This action cannot be undone.")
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

            Text("No Logs Yet")
                .font(.headline)
                .foregroundStyle(Tokens.textPrimary)

            Text("Logs will appear here as you use the app.")
                .font(.subheadline)
                .foregroundStyle(Tokens.textSecondary)
                .multilineTextAlignment(.center)

            Button("Refresh") {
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
