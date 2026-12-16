import SwiftUI

struct RootTabView: View {
    @EnvironmentObject private var router: AppRouter

    var body: some View {
        TabView(selection: $router.selectedTab) {
            StoreTabView()
                .tabItem {
                    Label("Store", systemImage: "bag")
                }
                .tag(AppRouter.Tab.store.rawValue)

            MyCardsView()
                .tabItem {
                    Label("My Cards", systemImage: "creditcard")
                }
                .tag(AppRouter.Tab.cards.rawValue)

            ToolsListView()
                .tabItem {
                    Label("Tools", systemImage: "wrench.and.screwdriver")
                }
                .tag(AppRouter.Tab.tools.rawValue)

            SettingsView()
                .tabItem {
                    Label("Settings", systemImage: "gearshape")
                }
                .tag(AppRouter.Tab.settings.rawValue)
        }
        .tint(Tokens.interactive)
        .sheet(item: $router.applyRequest) { request in
            ApplyFlowView(request: request)
            .tint(Tokens.interactive)
        }
    }
}
