import UIKit

@MainActor
enum Haptics {
    private static let notificationGenerator =
        UINotificationFeedbackGenerator()

    private static let impactGenerator =
        UIImpactFeedbackGenerator(style: .light)

    static func success() {
        notificationGenerator.prepare()
        notificationGenerator.notificationOccurred(.success)
    }

    static func light() {
        impactGenerator.prepare()
        impactGenerator.impactOccurred()
    }
}
