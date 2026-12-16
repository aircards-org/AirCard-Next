import Foundation
import Combine

struct ApplyRequest: Identifiable, Equatable {
    let id: UUID
    let productId: String
    let title: String

    init(productId: String, title: String) {
        self.id = UUID()
        self.productId = productId
        self.title = title
    }
}

@MainActor
final class AppRouter: ObservableObject {
    enum Tab: Int, CaseIterable {
        case store = 0
        case cards = 1
        case tools = 2
        case settings = 3
    }

    @Published var selectedTab: Int = Tab.store.rawValue
    @Published var applyRequest: ApplyRequest?

    func openApply(productId: String, title: String) {
        let normalizedProductId = productId.trimmingCharacters(
            in: .whitespacesAndNewlines
        )

        guard !normalizedProductId.isEmpty else {
            return
        }

        let normalizedTitle = title.trimmingCharacters(
            in: .whitespacesAndNewlines
        )

        applyRequest = ApplyRequest(
            productId: normalizedProductId,
            title: normalizedTitle.isEmpty ? "Apply Card Face" : normalizedTitle
        )
    }

    @discardableResult
    func handleURL(_ url: URL) -> Bool {
        guard
            let components = URLComponents(
                url: url,
                resolvingAgainstBaseURL: false
            ),
            components.scheme?.lowercased() == "aircard",
            let host = components.host?.lowercased(),
            components.user == nil,
            components.password == nil,
            components.port == nil
        else {
            return false
        }

        switch host {
        case "apply":
            return handleApplyURL(components)

        case "tab":
            return handleTabURL(components)

        default:
            return false
        }
    }

    private func handleApplyURL(_ components: URLComponents) -> Bool {
        guard
            components.path.isEmpty || components.path == "/",
            let items = components.queryItems
        else {
            return false
        }

        let productItems = items.filter { $0.name == "productId" }

        guard
            productItems.count == 1,
            let value = productItems.first?.value
        else {
            return false
        }

        let productId = value.trimmingCharacters(
            in: .whitespacesAndNewlines
        )

        guard
            !productId.isEmpty,
            productId.count <= 512,
            productId.rangeOfCharacter(from: .controlCharacters) == nil
        else {
            return false
        }

        let title = items.first(where: { $0.name == "title" })?.value
            ?? "Apply Card Face"

        openApply(
            productId: productId,
            title: String(title.prefix(128))
        )

        return true
    }

    private func handleTabURL(_ components: URLComponents) -> Bool {
        let path = components.path
            .trimmingCharacters(in: CharacterSet(charactersIn: "/"))
            .lowercased()

        let destination: Tab

        switch path {
        case "cards", "purchased":
            destination = .cards

        case "tools":
            destination = .tools

        case "settings":
            destination = .settings

        default:
            return false
        }

        applyRequest = nil
        selectedTab = destination.rawValue

        return true
    }
}
