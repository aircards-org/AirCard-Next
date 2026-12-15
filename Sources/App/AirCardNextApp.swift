import SwiftUI

@main
struct AirCardNextApp: App {
    @StateObject private var session = SessionStore()
    @StateObject private var router = AppRouter()
    @AppStorage("appearance") private var appearance = "system"

    private var colorScheme: ColorScheme? {
        switch appearance {
        case "light": return .light
        case "dark": return .dark
        default: return nil
        }
    }

    var body: some Scene {
        WindowGroup {
            RootTabView()
                .environmentObject(session)
                .environmentObject(router)
                .tint(Tokens.interactive)
                .preferredColorScheme(colorScheme)
                .onOpenURL { url in
                    router.handleURL(url)
                }
        }
    }
}
