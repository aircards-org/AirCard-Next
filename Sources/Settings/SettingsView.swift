import SwiftUI
import WebKit

struct SettingsView: View {
    @EnvironmentObject private var session: SessionStore

    // 由 AirCardNextApp 读取该键，并在应用根视图应用 preferredColorScheme。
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
                return "退出登录"
            case .clearDownloads:
                return "清除下载缓存"
            case .clearWebsiteData:
                return "清除网页数据"
            }
        }

        var message: String {
            switch self {
            case .signOut:
                return "将清除本机的登录信息及 AirCard 网站数据，已购买的内容不会受到影响。"
            case .clearDownloads:
                return "将删除已下载的交付文件缓存。需要使用时可重新下载。"
            case .clearWebsiteData:
                return "将清除应用内网页的 Cookie、缓存及本地存储。这可能会导致你退出登录。"
            }
        }

        var confirmationTitle: String {
            switch self {
            case .signOut:
                return "退出登录"
            case .clearDownloads, .clearWebsiteData:
                return "清除"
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
            .navigationTitle("设置")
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

                Button("取消", role: .cancel) {}
            } message: { operation in
                Text(operation.message)
            }
            .alert(item: $feedback) { feedback in
                Alert(
                    title: Text(feedback.title),
                    message: Text(feedback.message),
                    dismissButton: .default(Text("知道了"))
                )
            }
        }
    }

    private var appearanceSection: some View {
        Section("外观") {
            Picker("显示模式", selection: $appearance) {
                Text("跟随系统").tag("system")
                Text("浅色").tag("light")
                Text("深色").tag("dark")
            }
            .pickerStyle(.menu)
            .tint(Tokens.interactive)
            .foregroundStyle(Tokens.textPrimary)
        }
        .listRowBackground(Tokens.bgElevated)
    }

    private var accountSection: some View {
        Section("账户") {
            HStack {
                Text("登录状态")
                    .foregroundStyle(Tokens.textPrimary)

                Spacer()

                if activeOperation == .signOut {
                    ProgressView()
                        .controlSize(.small)
                        .accessibilityLabel("正在退出登录")
                } else {
                    Text(signInStatus)
                        .foregroundStyle(Tokens.textSecondary)
                }
            }

            if session.isSignedIn == true {
                Button(role: .destructive) {
                    pendingOperation = .signOut
                } label: {
                    Text("退出登录")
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
                    Text("清除下载缓存")
                        .foregroundStyle(Tokens.textPrimary)

                    Spacer()

                    if activeOperation == .clearDownloads {
                        ProgressView()
                            .controlSize(.small)
                            .accessibilityLabel("正在清除下载缓存")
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
                    Text("清除网页数据")
                        .foregroundStyle(Tokens.textPrimary)

                    Spacer()

                    if activeOperation == .clearWebsiteData {
                        ProgressView()
                            .controlSize(.small)
                            .accessibilityLabel("正在清除网页数据")
                    }
                }
                .contentShape(Rectangle())
            }
            .disabled(activeOperation != nil)
        } header: {
            Text("存储")
        } footer: {
            Text("清除下载缓存不会删除购买记录。清除网页数据可能需要重新登录。")
        }
        .listRowBackground(Tokens.bgElevated)
    }

    private var diagnosticsSection: some View {
        Section("诊断") {
            NavigationLink {
                LogView()
            } label: {
                Text("运行日志")
                    .foregroundStyle(Tokens.textPrimary)
            }
        }
        .listRowBackground(Tokens.bgElevated)
    }

    private var aboutSection: some View {
        Section {
            HStack {
                Text("版本")
                    .foregroundStyle(Tokens.textPrimary)

                Spacer()

                Text(versionText)
                    .foregroundStyle(Tokens.textSecondary)
            }

            NavigationLink {
                LicensesView()
            } label: {
                Text("开源许可")
                    .foregroundStyle(Tokens.textPrimary)
            }

            VStack(alignment: .leading, spacing: Tokens.Spacing.xs8) {
                Text("免责声明")
                    .foregroundStyle(Tokens.textPrimary)

                Text("本应用为独立开源项目，与 Apple Inc. 无关联，亦未获得其认可或授权。部分功能可能受设备型号及系统版本限制。使用前请备份重要数据，并自行评估相关风险。开发者不对因使用本应用而产生的数据丢失、设备异常等后果承担法律允许范围以外的责任。")
                    .font(.footnote)
                    .foregroundStyle(Tokens.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.vertical, Tokens.Spacing.xxs4)
        } header: {
            Text("关于")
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
            return "已登录"
        case .some(false):
            return "未登录"
        case .none:
            return "正在检查…"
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
            return "无法获取"
        }

        guard let cacheSize else {
            return "正在计算…"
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
                        title: "退出登录未完成",
                        message: "登录状态仍然有效，请稍后重试。"
                    )
                } else {
                    feedback = Feedback(
                        title: "已退出登录",
                        message: "本机的登录信息已清除。"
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
                        title: "清除完成",
                        message: "下载缓存已清除。"
                    )
                } catch {
                    refreshCacheSize()

                    feedback = Feedback(
                        title: "清除失败",
                        message: error.localizedDescription
                    )
                }

            case .clearWebsiteData:
                CookieSync.shared.clear()
                await removeWebsiteData(airCardOnly: false)
                await session.refresh()

                feedback = Feedback(
                    title: "清除完成",
                    message: "应用内网页数据已清除。"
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
