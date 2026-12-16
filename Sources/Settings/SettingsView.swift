import SwiftUI
import WebKit

struct SettingsView: View {
    @EnvironmentObject private var session: SessionStore

    // AirCardNextApp reads this key and applies preferredColorScheme to the app's root view.
    @AppStorage("appearance") private var appearance = "system"

    @State private var cacheSize: Int64?
    @State private var cacheSizeUnavailable = false
    @State private var cacheSizeTask: Task<Void, Never>?
    @State private var activeOperation: Operation?
    @State private var pendingOperation: Operation?
    @State private var feedback: Feedback?

    private enum Operation: String, Identifiable {
        case signOut
        case clearDownloads
        case clearWebsiteData

        var id: String { rawValue }

        var title: String {
            switch self {
            case .signOut:
                return "Sign Out"
            case .clearDownloads:
                return "Clear Download Cache"
            case .clearWebsiteData:
                return "Clear Website Data"
            }
        }

        var message: String {
            switch self {
            case .signOut:
                return "This will clear your sign-in information and AirCard website data from this device. Your purchases won't be affected."
            case .clearDownloads:
                return "This will delete cached copies of downloaded files. You can download them again when needed."
            case .clearWebsiteData:
                return "This will clear cookies, cached files, and local storage for websites in the app. You may be signed out."
            }
        }

        var confirmationTitle: String {
            switch self {
            case .signOut:
                return "Sign Out"
            case .clearDownloads, .clearWebsiteData:
                return "Clear"
            }
        }
    }

    private struct Feedback: Identifiable {
        let id = UUID()
        let title: String
        let message: String
    }

    var body: some View {
        NavigationStack {
            List {
                appearanceSection
                accountSection
                storageSection
                diagnosticsSection
                aboutSection
            }
            .listStyle(.insetGrouped)
            .scrollContentBackground(.hidden)
            .background(Tokens.bgSecondary)
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.large)
            .onAppear {
                refreshCacheSize()
            }
            .onDisappear {
                cacheSizeTask?.cancel()
                cacheSizeTask = nil
            }
            .confirmationDialog(
                pendingOperation?.title ?? "",
                isPresented: Binding(
                    get: { pendingOperation != nil },
                    set: { isPresented in
                        if !isPresented {
                            pendingOperation = nil
                        }
                    }
                ),
                titleVisibility: .visible,
                presenting: pendingOperation
            ) { operation in
                Button(operation.confirmationTitle, role: .destructive) {
                    perform(operation)
                }

                Button("Cancel", role: .cancel) {}
            } message: { operation in
                Text(operation.message)
            }
            .alert(item: $feedback) { feedback in
                Alert(
                    title: Text(feedback.title),
                    message: Text(feedback.message),
                    dismissButton: .default(Text("Got It"))
                )
            }
        }
    }

    private var appearanceSection: some View {
        Section("Appearance") {
            Picker("Display Mode", selection: $appearance) {
                Text("System").tag("system")
                Text("Light").tag("light")
                Text("Dark").tag("dark")
            }
            .pickerStyle(.menu)
            .tint(Tokens.interactive)
            .foregroundStyle(Tokens.textPrimary)
        }
        .listRowBackground(Tokens.bgElevated)
    }

    private var accountSection: some View {
        Section("Account") {
            HStack {
                Text("Sign-In Status")
                    .foregroundStyle(Tokens.textPrimary)

                Spacer()

                if activeOperation == .signOut {
                    ProgressView()
                        .controlSize(.small)
                        .accessibilityLabel("Signing out")
                } else {
                    Text(signInStatus)
                        .foregroundStyle(Tokens.textSecondary)
                }
            }

            if session.isSignedIn == true {
                Button(role: .destructive) {
                    pendingOperation = .signOut
                } label: {
                    Text("Sign Out")
                        .foregroundStyle(Tokens.destructive)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .contentShape(Rectangle())
                }
                .disabled(activeOperation != nil)
            }
        }
        .listRowBackground(Tokens.bgElevated)
    }

    private var storageSection: some View {
        Section {
            Button {
                pendingOperation = .clearDownloads
            } label: {
                HStack {
                    Text("Clear Download Cache")
                        .foregroundStyle(Tokens.textPrimary)

                    Spacer()

                    if activeOperation == .clearDownloads {
                        ProgressView()
                            .controlSize(.small)
                            .accessibilityLabel("Clearing download cache")
                    } else {
                        Text(cacheSizeText)
                            .font(.subheadline)
                            .foregroundStyle(Tokens.textSecondary)
                    }
                }
                .contentShape(Rectangle())
            }
            .disabled(activeOperation != nil || cacheSize == 0)

            Button {
                pendingOperation = .clearWebsiteData
            } label: {
                HStack {
                    Text("Clear Website Data")
                        .foregroundStyle(Tokens.textPrimary)

                    Spacer()

                    if activeOperation == .clearWebsiteData {
                        ProgressView()
                            .controlSize(.small)
                            .accessibilityLabel("Clearing website data")
                    }
                }
                .contentShape(Rectangle())
            }
            .disabled(activeOperation != nil)
        } header: {
            Text("Storage")
        } footer: {
            Text("Clearing the download cache won't delete your purchase history. You may need to sign in again after clearing website data.")
        }
        .listRowBackground(Tokens.bgElevated)
    }

    private var diagnosticsSection: some View {
        Section("Diagnostics") {
            NavigationLink {
                LogView()
            } label: {
                Text("Logs")
                    .foregroundStyle(Tokens.textPrimary)
            }
        }
        .listRowBackground(Tokens.bgElevated)
    }

    private var aboutSection: some View {
        Section {
            HStack {
                Text("Version")
                    .foregroundStyle(Tokens.textPrimary)

                Spacer()

                Text(versionText)
                    .foregroundStyle(Tokens.textSecondary)
            }

            NavigationLink {
                LicensesView()
            } label: {
                Text("Open Source Licenses")
                    .foregroundStyle(Tokens.textPrimary)
            }

            VStack(alignment: .leading, spacing: Tokens.Spacing.xs8) {
                Text("Disclaimer")
                    .foregroundStyle(Tokens.textPrimary)

                Text("This app is an independent open source project and is not affiliated with, endorsed by, or authorized by Apple Inc. Some features may be limited by your device model or system version. Back up important data and assess the risks before using this app. To the extent permitted by law, the developer is not liable for data loss, device malfunctions, or other consequences of using this app.")
                    .font(.footnote)
                    .foregroundStyle(Tokens.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.vertical, Tokens.Spacing.xxs4)
        } header: {
            Text("About")
        } footer: {
            Text("AirCard Next")
                .frame(maxWidth: .infinity, alignment: .center)
                .padding(.top, Tokens.Spacing.sm12)
        }
        .listRowBackground(Tokens.bgElevated)
    }

    private var signInStatus: String {
        switch session.isSignedIn {
        case .some(true):
            return "Signed In"
        case .some(false):
            return "Not Signed In"
        case .none:
            return "Checking…"
        }
    }

    private var versionText: String {
        let info = Bundle.main.infoDictionary
        let version = info?["CFBundleShortVersionString"] as? String ?? "—"
        let build = info?["CFBundleVersion"] as? String ?? "—"
        return "\(version) (\(build))"
    }

    private var cacheSizeText: String {
        if cacheSizeUnavailable {
            return "Unavailable"
        }

        guard let cacheSize else {
            return "Calculating…"
        }

        if cacheSize == 0 {
            return "0 KB"
        }

        return ByteCountFormatter.string(
            fromByteCount: cacheSize,
            countStyle: .file
        )
    }

    @MainActor
    private func perform(_ operation: Operation) {
        guard activeOperation == nil else { return }

        pendingOperation = nil
        activeOperation = operation

        Task { @MainActor in
            defer {
                activeOperation = nil
            }

            switch operation {
            case .signOut:
                CookieSync.shared.clear()
                await removeWebsiteData(airCardOnly: true)
                await session.refresh()

                if session.isSignedIn == true {
                    feedback = Feedback(
                        title: "Couldn't Sign Out",
                        message: "You're still signed in. Please try again later."
                    )
                } else {
                    feedback = Feedback(
                        title: "Signed Out",
                        message: "Your sign-in information has been cleared from this device."
                    )
                }

            case .clearDownloads:
                cacheSizeTask?.cancel()
                cacheSizeTask = nil

                do {
                    try await Task.detached(priority: .utility) {
                        try DeliveryCache.removeAll()
                    }.value

                    cacheSize = 0
                    cacheSizeUnavailable = false

                    feedback = Feedback(
                        title: "Cache Cleared",
                        message: "The download cache has been cleared."
                    )
                } catch {
                    refreshCacheSize()

                    feedback = Feedback(
                        title: "Couldn't Clear Cache",
                        message: error.localizedDescription
                    )
                }

            case .clearWebsiteData:
                CookieSync.shared.clear()
                await removeWebsiteData(airCardOnly: false)
                await session.refresh()

                feedback = Feedback(
                    title: "Website Data Cleared",
                    message: "Website data has been cleared from the app."
                )
            }
        }
    }

    @MainActor
    private func removeWebsiteData(airCardOnly: Bool) async {
        let store = WKWebsiteDataStore.default()
        let types = WKWebsiteDataStore.allWebsiteDataTypes()

        if airCardOnly {
            let records = await store.dataRecords(ofTypes: types)

            let matchingRecords = records.filter { record in
                let domain = record.displayName
                    .lowercased()
                    .trimmingCharacters(in: CharacterSet(charactersIn: "."))

                return domain == "aircards.org"
                    || domain.hasSuffix(".aircards.org")
            }

            if !matchingRecords.isEmpty {
                await store.removeData(
                    ofTypes: types,
                    for: matchingRecords
                )
            }
        } else {
            await store.removeData(
                ofTypes: types,
                modifiedSince: .distantPast
            )
        }
    }

    @MainActor
    private func refreshCacheSize() {
        cacheSizeTask?.cancel()
        cacheSizeUnavailable = false

        cacheSizeTask = Task { @MainActor in
            do {
                let size = try await Task.detached(priority: .utility) {
                    try DeliveryCache.size()
                }.value

                guard !Task.isCancelled else { return }

                cacheSize = size
                cacheSizeUnavailable = false
            } catch {
                guard !Task.isCancelled else { return }

                cacheSize = nil
                cacheSizeUnavailable = true
            }
        }
    }
}

private enum DeliveryCache {
    private static func directoryURL() throws -> URL {
        let caches = try FileManager.default.url(
            for: .cachesDirectory,
            in: .userDomainMask,
            appropriateFor: nil,
            create: false
        )

        return caches.appendingPathComponent(
            "Deliveries",
            isDirectory: true
        )
    }

    static func size() throws -> Int64 {
        let fileManager = FileManager.default
        let directory = try directoryURL()

        guard fileManager.fileExists(atPath: directory.path) else {
            return 0
        }

        let keys: Set<URLResourceKey> = [
            .isRegularFileKey,
            .isSymbolicLinkKey,
            .fileSizeKey
        ]

        var enumerationError: Error?

        guard let enumerator = fileManager.enumerator(
            at: directory,
            includingPropertiesForKeys: Array(keys),
            options: [],
            errorHandler: { _, error in
                enumerationError = error
                return false
            }
        ) else {
            throw CocoaError(.fileReadUnknown)
        }

        var total: Int64 = 0

        for case let fileURL as URL in enumerator {
            let values = try fileURL.resourceValues(forKeys: keys)

            guard values.isRegularFile == true,
                  values.isSymbolicLink != true else {
                continue
            }

            total += Int64(values.fileSize ?? 0)
        }

        if let enumerationError {
            throw enumerationError
        }

        return total
    }

    static func removeAll() throws {
        let fileManager = FileManager.default
        let directory = try directoryURL()

        guard fileManager.fileExists(atPath: directory.path) else {
            return
        }

        try fileManager.removeItem(at: directory)
    }
}
