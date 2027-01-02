// SPDX-License-Identifier: GPL-3.0-only
//
//  AboutView.swift
//

import SwiftUI

struct AboutView: View {
    @EnvironmentObject private var language: LanguageManager
    @EnvironmentObject private var model: AppModel
    @ObservedObject private var updates = UpdateChecker.shared

    var body: some View {
        List {
            Section {
                HStack(spacing: 12) {
                    BrandMark(size: 44)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(Brand.name).font(.headline)
                        Text(L("Your Wallet, your card art")).font(.caption).foregroundStyle(.secondary)
                    }
                }
                .padding(.vertical, 6)
                Link(destination: Brand.website) {
                    Label(L("aircards.org"), systemImage: "globe")
                }
                Link(destination: Brand.gitHub) {
                    Label {
                        Text(L("Star us on GitHub"))
                    } icon: {
                        Image(systemName: "star.fill")
                            .foregroundStyle(.yellow)
                    }
                }
            }

            Section {
                Picker(selection: Binding(
                    get: { language.current },
                    set: { language.select($0) }
                )) {
                    ForEach(AppLanguage.allCases) { option in
                        Text(option.displayName).tag(option)
                    }
                } label: {
                    Label(L("Language"), systemImage: "globe")
                }
            }

            Section {
                LabeledContent(L("Supported OS"), value: Brand.osRange)
                LabeledContent("iOS", value: UIDevice.current.systemVersion)
            }

            Section {
                if let release = updates.available {
                    Link(destination: release.url) {
                        HStack {
                            Label(
                                String(format: L("Update available: %@"), release.version),
                                systemImage: "arrow.down.circle.fill")
                            Spacer()
                            Circle().fill(.red).frame(width: 8, height: 8)
                        }
                    }
                }
                Button {
                    Task { await updates.checkNow() }
                } label: {
                    HStack {
                        Label(L("Check for Updates"), systemImage: "arrow.triangle.2.circlepath")
                        Spacer()
                        if updates.checking {
                            ProgressView()
                        } else if updates.checkFailed {
                            Text(L("Update check failed")).foregroundStyle(.secondary)
                        } else if updates.upToDate {
                            Text(L("Up to date")).foregroundStyle(.secondary)
                        }
                        if updates.available != nil {
                            Circle().fill(.red).frame(width: 8, height: 8)
                        }
                    }
                }
                .disabled(updates.checking)
            } footer: {
                Text(L("AltStore/SideStore users can also update from the official source."))
            }

            Section {
                NavigationLink {
                    SandboxTokenView()
                } label: {
                    Label(L("Sandbox Token (blobswap)"), systemImage: "key.horizontal")
                }
                NavigationLink {
                    DiagnosticsView()
                } label: {
                    Label(L("Diagnostics"), systemImage: "stethoscope")
                }
                NavigationLink {
                    LogView()
                } label: {
                    Label(L("Session Log"), systemImage: "terminal")
                }
                NavigationLink {
                    CreditsView()
                } label: {
                    Label(L("Credits & Licenses"), systemImage: "text.book.closed")
                }
            }

            Section {
                Text(L("For learning and research. Rewriting system files is unofficial and may make Wallet, SpringBoard or call recording behave unexpectedly. Originals are backed up first, but use at your own risk."))
                    .font(.footnote).foregroundStyle(.secondary)
            } footer: {
                footer
            }
        }
        .navigationTitle(L("About"))
    }

    private var footer: some View {
        let year = Calendar.current.component(.year, from: .now)
        return VStack(spacing: 8) {
            Text("Version: \(Brand.version) (\(Brand.build))")
                .foregroundStyle(.secondary)
            Text("© \(String(year)) AirCard Next contributors. GPL-3.0.")
                .foregroundStyle(.secondary.opacity(0.5))
        }
        .font(.caption)
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
    }
}

// MARK: - Credits (separate page, like GestaltX)

struct CreditsView: View {
    private struct Credit: Identifiable {
        let id = UUID()
        let name: String
        let author: String
        let license: String
        let url: String
    }

    private let credits: [Credit] = [
        .init(name: "Facet", author: "huami1314", license: "GPL-3.0",
              url: "https://github.com/huami1314/Facet"),
        .init(name: "hotd0g", author: "Simon Münch (lostfnm)", license: "GPL-3.0",
              url: "https://github.com/lostfnm/hotd0g"),
        .init(name: "blobswap", author: "YangJiiii · rooootdev", license: "GPL-3.0",
              url: "https://github.com/YangJiiii/blobswap"),
        .init(name: "Device Toolbox (AI Home Organizer)", author: "Baby (ios151)", license: "Open Source",
              url: "https://github.com/ios151/Scripting"),
        .init(name: "WCLab", author: "huami1314", license: "GPL-3.0",
              url: "https://github.com/huami1314/WCLab"),
        .init(name: "NeoSpring", author: "rooootdev · neonmodder123 · skadz108", license: "GPL-3.0",
              url: "https://github.com/rooootdev/neospring"),
        .init(name: "Ketamine", author: "Nouvborne", license: "GPL-3.0",
              url: "https://github.com/Nouvborne/Ketamine"),
        .init(name: "AirCard-iOS", author: "Johnny Franks", license: "MIT",
              url: "https://github.com/Mak5er/AirCard-iOS"),
        .init(name: "AirBeep", author: "LinkPass888", license: "GPL-3.0",
              url: "https://github.com/LinkPass888/AirBeep"),
        .init(name: "Nugget", author: "leminlimez", license: "GPL-3.0",
              url: "https://github.com/leminlimez/Nugget"),
        .init(name: "GoldenNugget", author: "GoldensHQ", license: "AGPL-3.0",
              url: "https://github.com/GoldensHQ/GoldenNugget"),
        .init(name: "AirliftSilence", author: "YiHoooong", license: "MIT",
              url: "https://github.com/YiHoooong/AirliftSilence"),
    ]

    var body: some View {
        List {
            Section(L("License")) {
                Text("GNU GPL v3")
                Text(L("AirCard Next is based on Facet and released under the GNU GPL v3. Source is available in the repository above."))
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }

            Section(L("Credits")) {
                ForEach(credits) { credit in
                    Link(destination: URL(string: credit.url)!) {
                        HStack(alignment: .firstTextBaseline) {
                            VStack(alignment: .leading, spacing: 3) {
                                Text(credit.name).foregroundStyle(.primary)
                                Text(credit.author).font(.caption).foregroundStyle(.secondary)
                            }
                            Spacer(minLength: 8)
                            Text(credit.license).font(.caption).foregroundStyle(.secondary)
                        }
                    }
                }
            }

        }
        .navigationTitle(L("Credits & Licenses"))
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - Sandbox Token (blobswap)

struct SandboxTokenView: View {
    @State private var paths: [String] = Hotd0g.activeTokenPaths
    @State private var statusMessage: String?

    var body: some View {
        List {
            Section {
                Button {
                    pasteFromClipboard()
                } label: {
                    Label(L("Paste Token from Clipboard"), systemImage: "doc.on.clipboard")
                }
                if !paths.isEmpty {
                    Button(role: .destructive) {
                        Hotd0g.clearImportedTokens()
                        paths = []
                        statusMessage = L("Imported tokens cleared.")
                    } label: {
                        Label(L("Clear Imported Tokens"), systemImage: "trash")
                    }
                }
            } header: {
                Text(L("Activation Helper"))
            } footer: {
                Text(L("Paste a sandbox token copied from YangJiiii/blobswap (hotd0g helper) so AirCard Next can run with any Bundle ID without needing the exact profile App ID."))
            }

            if !paths.isEmpty {
                Section(L("Active Token Paths")) {
                    ForEach(paths, id: \.self) { p in
                        Text(p)
                            .font(.caption.monospaced())
                            .foregroundStyle(.secondary)
                    }
                }
            }

            Section {
                Link(destination: URL(string: "https://github.com/YangJiiii/blobswap")!) {
                    Label("YangJiiii / blobswap", systemImage: "arrow.up.right.square")
                }
            }
        }
        .navigationTitle(L("Sandbox Token (blobswap)"))
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { paths = Hotd0g.activeTokenPaths }
        .alert(Brand.name, isPresented: Binding(
            get: { statusMessage != nil },
            set: { if !$0 { statusMessage = nil } }
        )) {
            Button(L("OK")) { statusMessage = nil }
        } message: {
            Text(statusMessage ?? "")
        }
    }

    private func pasteFromClipboard() {
        guard let raw = UIPasteboard.general.string?.trimmingCharacters(in: .whitespacesAndNewlines),
              !raw.isEmpty else {
            statusMessage = L("Clipboard is empty.")
            return
        }
        let result = Hotd0g.importTokens(raw)
        paths = Hotd0g.activeTokenPaths
        if result.consumed > 0 {
            statusMessage = L("Token imported and activated.")
        } else {
            statusMessage = L("Invalid or expired sandbox token.")
        }
    }
}

// MARK: - Diagnostics

struct DiagnosticsView: View {
    @EnvironmentObject private var model: AppModel
    @State private var route: AccessRoute = Hotd0g.route
    @State private var text = ""
    @State private var running = false
    @State private var copied = false

    var body: some View {
        List {
            Section {
                Picker(L("Access Route"), selection: $route) {
                    ForEach(AccessRoute.allCases, id: \.self) { option in
                        Text(L(option.label)).tag(option)
                    }
                }
                .onChange(of: route) { newValue in
                    Hotd0g.route = newValue
                }
                // No route change during a write/restore transaction;
                // Hotd0g also defers programmatic changes.
                .disabled(model.busy)
                HStack {
                    Text("worse_query")
                    Spacer()
                    Text(Hotd0g.worseQueryAvailable ? L("Available") : L("Unavailable"))
                        .foregroundStyle(.secondary)
                }
            } header: {
                Text(L("Access Route"))
            } footer: {
                Text(L("Automatic tries worse_query first and falls back to hotd0g. Where worse_query cannot work (patched iOS build or App Group removed or changed by signing), hotd0g is always used. Changing the route applies to new grants; permissions already granted may stay effective until the app exits."))
            }
            Section {
                Button {
                    Task { await run() }
                } label: {
                    HStack {
                        Label(L("Run diagnostics"), systemImage: "play.circle")
                        Spacer()
                        if running { ProgressView() }
                    }
                }
                .disabled(running)
            }
            if !text.isEmpty {
                Section {
                    Text(text)
                        .font(.caption2.monospaced())
                        .textSelection(.enabled)
                    Button {
                        UIPasteboard.general.string = text
                        copied = true
                        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { copied = false }
                    } label: {
                        Label(copied ? L("Copied") : L("Copy"), systemImage: copied ? "checkmark" : "doc.on.doc")
                    }
                }
            }
        }
        .navigationTitle(L("Diagnostics"))
        .navigationBarTitleDisplayMode(.inline)
    }

    private func run() async {
        running = true
        await model.runDiagnostics()
        text = "# Wallet\n" + model.diagnostics
        running = false
    }
}
