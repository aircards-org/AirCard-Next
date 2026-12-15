import Foundation
import Combine

@MainActor
final class SessionStore: ObservableObject {
    @Published private(set) var isSignedIn: Bool?
    @Published private(set) var purchases: [Purchase] = []
    @Published private(set) var isLoading = false
    @Published private(set) var hasLoaded = false
    @Published private(set) var lastError: CommerceError?

    private var refreshTask: Task<Void, Never>?

    @discardableResult
    func refresh() async -> [Purchase] {
        if let refreshTask {
            await refreshTask.value
            return purchases
        }

        isLoading = true
        lastError = nil

        let task = Task { @MainActor [weak self] in
            guard let self else {
                return
            }

            defer {
                self.isLoading = false
                self.refreshTask = nil
            }

            do {
                let purchases = try await CommerceClient.shared.fetchMe()

                try Task.checkCancellation()

                self.purchases = purchases
                self.isSignedIn = true
                self.hasLoaded = true
                self.lastError = nil
            } catch is CancellationError {
                return
            } catch let error as CommerceError {
                switch error {
                case .unauthenticated:
                    self.isSignedIn = false
                    self.purchases = []
                    self.lastError = nil
                case .notPurchased,
                     .downloadFailed(_),
                     .invalidImage,
                     .network(_):
                    self.lastError = error
                }
            } catch {
                self.lastError = .network(error.localizedDescription)
            }
        }

        refreshTask = task
        await task.value
        return purchases
    }

    func diffNewPurchases(since ids: Set<String>) -> [Purchase] {
        var seenIDs = ids

        return purchases.filter { purchase in
            seenIDs.insert(purchase.id).inserted
        }
    }

    func snapshotIDs() -> Set<String> {
        Set(purchases.map(\.id))
    }
}
