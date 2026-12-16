import SwiftUI

struct ToolsListView: View {
    @State private var toastMessage: String?
    @State private var toastTask: Task<Void, Never>?

    var body: some View {
        NavigationStack {
            List {
                Section("Appearance") {
                    toolRow(
                        "App Icon",
                        systemImage: "app.badge",
                        enabled: FeatureFlags.iconTheme
                    )

                    toolRow(
                        "Badges",
                        systemImage: "bell.badge",
                        enabled: FeatureFlags.badges
                    )

                    toolRow(
                        "Status Bar",
                        systemImage: "antenna.radiowaves.left.and.right",
                        enabled: FeatureFlags.statusBar
                    )
                }
                .listRowBackground(Tokens.bgElevated)

                Section("System") {
                    toolRow(
                        "Camera Options",
                        systemImage: "camera",
                        enabled: FeatureFlags.cameraOptions
                    )

                    toolRow(
                        "System Options",
                        systemImage: "gearshape.2",
                        enabled: FeatureFlags.systemOptions
                    )

                    toolRow(
                        "Call Tones",
                        systemImage: "phone",
                        enabled: FeatureFlags.callTone
                    )
                }
                .listRowBackground(Tokens.bgElevated)

                Section("Automation") {
                    toolRow(
                        "Shortcuts and Widgets",
                        systemImage: "square.grid.2x2",
                        enabled: FeatureFlags.widgets
                    )
                }
                .listRowBackground(Tokens.bgElevated)

                Section("Maintenance") {
                    toolRow(
                        "Refresh Home Screen",
                        systemImage: "arrow.clockwise",
                        enabled: FeatureFlags.springBoardRefresh
                    ) {
                        WalletCardService.shared.refreshSpringBoard()
                        showToast("Refresh requested")
                    }

                    if FeatureFlags.logViewer {
                        NavigationLink {
                            LogView()
                        } label: {
                            toolLabel(
                                "Logs",
                                systemImage: "doc.text",
                                enabled: true
                            )
                        }
                    } else {
                        toolRow(
                            "Logs",
                            systemImage: "doc.text",
                            enabled: false
                        )
                    }
                }
                .listRowBackground(Tokens.bgElevated)
            }
            .listStyle(.insetGrouped)
            .scrollContentBackground(.hidden)
            .background(Tokens.bgSecondary)
            .navigationTitle("Tools")
            .navigationBarTitleDisplayMode(.large)
            .overlay(alignment: .bottom) {
                if let toastMessage {
                    Text(toastMessage)
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(Tokens.textPrimary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, Tokens.Spacing.lg20)
                        .padding(.vertical, Tokens.Spacing.sm12)
                        .background(
                            .regularMaterial,
                            in: Capsule()
                        )
                        .shadow(
                            color: .black.opacity(0.1),
                            radius: 12,
                            y: 4
                        )
                        .padding(.horizontal, Tokens.Spacing.pageHorizontal20)
                        .padding(.bottom, Tokens.Spacing.xl24)
                        .transition(
                            .move(edge: .bottom)
                                .combined(with: .opacity)
                        )
                        .allowsHitTesting(false)
                        .accessibilityLabel(toastMessage)
                }
            }
            .onDisappear {
                toastTask?.cancel()
                toastTask = nil
                toastMessage = nil
            }
        }
    }

    private func toolRow(
        _ title: String,
        systemImage: String,
        enabled: Bool,
        action: (() -> Void)? = nil
    ) -> some View {
        Button {
            guard enabled else {
                showToast("This feature will be available in a future update.")
                return
            }

            if let action {
                action()
            } else {
                showToast("This feature isn't available yet.")
            }
        } label: {
            toolLabel(
                title,
                systemImage: systemImage,
                enabled: enabled
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityHint(enabled ? "" : "This feature will be available in a future update.")
    }

    private func toolLabel(
        _ title: String,
        systemImage: String,
        enabled: Bool
    ) -> some View {
        HStack(spacing: Tokens.Spacing.sm12) {
            Image(systemName: systemImage)
                .symbolRenderingMode(.monochrome)
                .font(.body)
                .foregroundStyle(
                    enabled ? Tokens.textPrimary : Tokens.textTertiary
                )
                .frame(width: 24, height: 24)
                .accessibilityHidden(true)

            Text(title)
                .foregroundStyle(
                    enabled ? Tokens.textPrimary : Tokens.textTertiary
                )

            Spacer(minLength: Tokens.Spacing.xs8)

            if !enabled {
                Text("Future Update")
                    .font(.subheadline)
                    .foregroundStyle(Tokens.textTertiary)
            }
        }
        .padding(.vertical, Tokens.Spacing.xxs4)
    }

    private func showToast(_ message: String) {
        toastTask?.cancel()

        withAnimation(.easeOut(duration: 0.2)) {
            toastMessage = message
        }

        toastTask = Task { @MainActor in
            do {
                try await Task.sleep(nanoseconds: 2_000_000_000)
            } catch {
                return
            }

            guard !Task.isCancelled else { return }

            withAnimation(.easeIn(duration: 0.2)) {
                toastMessage = nil
            }
        }
    }
}
