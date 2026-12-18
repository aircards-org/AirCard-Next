// SPDX-License-Identifier: GPL-3.0-only
//
//  RootView.swift
//  Root: Community (aircards.org web view) / Wallet / Backups / About tabs,
//  first-run welcome. The Community tab has no native navigation bar; the
//  website owns its header. Native code never reads website login state.
//

import SwiftUI

struct RootView: View {
    @EnvironmentObject private var model: AppModel
    @EnvironmentObject private var language: LanguageManager
    @AppStorage("Facet.acceptedWelcome.v2") private var acceptedWelcome = false
    @ObservedObject private var updates = UpdateChecker.shared
    @Environment(\.openURL) private var openURL
    @State private var tab = 3

    var body: some View {
        TabView(selection: $tab) {
            // AirCardNext: community web tab, deliberately not wrapped in a
            // NavigationStack so the site header is the only header.
            CommunityView(onOpenWalletTool: { tab = 0 })
                .tabItem { Label(L("Community"), systemImage: "globe") }
                .tag(3)
            NavigationStack { WalletCardTool() }
                .tabItem { Label(L("Wallet"), systemImage: "creditcard") }
                .tag(0)
            NavigationStack { BackupsView() }
                .tabItem { Label(L("Backups"), systemImage: "clock.arrow.circlepath") }
                .tag(1)
            NavigationStack { AboutView() }
                .tabItem { Label(L("About"), systemImage: "info.circle") }
                .badge(updates.available == nil ? nil : Text("●"))
                .tag(2)
        }
        .tint(.blue)
        // Rebuild the tab hierarchy when the in-app language changes so
        // every localized string (and the Community start URL) refreshes
        // immediately, without an app restart.
        .id(language.current)
        .environment(\.locale, language.current.locale)
        .task { await model.bootstrap() }
        .task { await updates.checkIfDue() }
        .alert(
            L("Update Available"),
            isPresented: Binding(
                get: { updates.shouldAnnounce },
                set: { if !$0, let release = updates.available { updates.dismiss(release) } })
        ) {
            if let release = updates.available {
                Button(L("Download")) {
                    openURL(release.url)
                    updates.dismiss(release)
                }
            }
            Button(L("Later"), role: .cancel) {
                if let release = updates.available { updates.dismiss(release) }
            }
        } message: {
            if let release = updates.available {
                Text(String(format: L("AirCard Next %@ is available. Download the new IPA and reinstall, or update from the AltStore/SideStore source."),
                            release.version))
            }
        }
        .sheet(isPresented: Binding(get: { !acceptedWelcome }, set: { _ in })) {
            WelcomeView { acceptedWelcome = true }
        }
        .fullScreenCover(isPresented: $model.isRespringing) {
            NeoSpringView()
        }
        .onAppear {
            if RespringBridge.consumePending() {
                model.respring()
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .facetTriggerRespring)) { _ in
            _ = RespringBridge.consumePending()
            model.respring()
        }
    }
}

/// App icon rendered as a small rounded logo for headers.
struct BrandMark: View {
    var size: CGFloat = 44
    var body: some View {
        Image("AppMark")
            .resizable()
            .frame(width: size, height: size)
            .clipShape(RoundedRectangle(cornerRadius: size * 0.22, style: .continuous))
            .accessibilityHidden(true)
    }
}
