import SwiftUI

struct RootTabView: View {
    @EnvironmentObject private var router: AppRouter

    var body: some View {
        TabView(selection: $router.selectedTab) {
            StoreTabView()
                .tabItem {
                    Label("商城", systemImage: "bag")
                }
                .tag(AppRouter.Tab.store.rawValue)

            MyCardsView()
                .tabItem {
                    Label("我的卡面", systemImage: "creditcard")
                }
                .tag(AppRouter.Tab.cards.rawValue)

            ToolsListView()
                .tabItem {
                    Label("工具", systemImage: "wrench.and.screwdriver")
                }
                .tag(AppRouter.Tab.tools.rawValue)

            SettingsView()
                .tabItem {
                    Label("设置", systemImage: "gearshape")
                }
                .tag(AppRouter.Tab.settings.rawValue)
        }
        .tint(Tokens.interactive)
        .sheet(item: $router.applyRequest) { request in
            ApplyFlowView(
                productId: request.productId,
                title: request.title
            )
            .tint(Tokens.interactive)
        }
    }
}
