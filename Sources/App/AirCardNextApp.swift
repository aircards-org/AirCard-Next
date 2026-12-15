import SwiftUI

@main
struct AirCardNextApp: App {
    @StateObject private var session = SessionStore()
    @StateObject private var router = AppRouter()

    var body: some Scene {
        WindowGroup {
            RootTabView()
                .environmentObject(session)
                .environmentObject(router)
                .tint(Tokens.interactive)
                .onOpenURL { url in
                    router.handleURL(url)
                }
        }
    }
}
