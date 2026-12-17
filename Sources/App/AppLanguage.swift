// SPDX-License-Identifier: GPL-3.0-only
//
//  AppLanguage.swift
//  In-app language selection. The app defaults to English on first launch
//  (it does not follow the system language); the user can switch between
//  the bundled localizations in About > Language. The choice is persisted
//  and applied immediately by rebuilding the root tab view.
//

import Foundation
import SwiftUI

/// Localizations bundled with the app, in display order.
enum AppLanguage: String, CaseIterable, Identifiable {
    case english = "en"
    case simplifiedChinese = "zh-Hans"
    case traditionalChinese = "zh-Hant"

    var id: String { rawValue }

    /// Name shown in the picker, always in the language itself.
    var displayName: String {
        switch self {
        case .english: return "English"
        case .simplifiedChinese: return "简体中文"
        case .traditionalChinese: return "繁體中文"
        }
    }

    var locale: Locale { Locale(identifier: rawValue) }

    /// Matching locale path on aircards.org for the Community tab.
    var websitePath: String {
        switch self {
        case .english: return "/en/"
        case .simplifiedChinese: return "/zh-CN/"
        case .traditionalChinese: return "/zh-TW/"
        }
    }

    /// Accept-Language value sent with the Community tab's first request.
    var acceptLanguage: String {
        switch self {
        case .english: return "en"
        case .simplifiedChinese: return "zh-CN"
        case .traditionalChinese: return "zh-TW"
        }
    }
}

/// Bundle subclass that resolves localized strings from the selected
/// language's .lproj instead of the system-preferred localization.
/// Installed once on Bundle.main; L()/NSLocalizedString and SwiftUI
/// LocalizedStringKey lookups then follow the in-app choice.
private final class LocalizedBundle: Bundle, @unchecked Sendable {
    override func localizedString(forKey key: String,
                                  value: String?,
                                  table tableName: String?) -> String {
        guard let path = Bundle.main.path(
                forResource: LanguageManager.shared.current.rawValue,
                ofType: "lproj"),
              let languageBundle = Bundle(path: path) else {
            return super.localizedString(forKey: key, value: value, table: tableName)
        }
        return languageBundle.localizedString(forKey: key, value: value, table: tableName)
    }
}

final class LanguageManager: ObservableObject {
    static let shared = LanguageManager()

    private static let defaultsKey = "AirCardNext.appLanguage"

    /// English unless the user has picked a language in the app. The
    /// system language is deliberately not consulted.
    @Published private(set) var current: AppLanguage {
        didSet {
            UserDefaults.standard.set(current.rawValue, forKey: Self.defaultsKey)
        }
    }

    private init() {
        let saved = UserDefaults.standard.string(forKey: Self.defaultsKey)
        current = saved.flatMap(AppLanguage.init(rawValue:)) ?? .english
    }

    /// Install the localized bundle override. Call once at launch, before
    /// any view renders localized text.
    func activate() {
        object_setClass(Bundle.main, LocalizedBundle.self)
    }

    func select(_ language: AppLanguage) {
        guard language != current else { return }
        current = language
    }
}
