// SPDX-License-Identifier: GPL-3.0-only
//
//  FacetApp.swift
//

import SwiftUI

@main
struct FacetApp: App {
    @StateObject private var model = AppModel()

    init() {
        // Default to English; apply the in-app language choice before
        // any view renders localized text.
        LanguageManager.shared.activate()
        Hotd0g.consumeSavedTokens()
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(LanguageManager.shared)
                .environmentObject(model)
        }
    }
}
