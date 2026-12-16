import SwiftUI
import UIKit

struct ApplyLocalFlowView: View {
    private let image: UIImage
    private let card: WalletCard

    @Environment(\.dismiss) private var dismiss

    init(image: UIImage, card: WalletCard) {
        self.image = image
        self.card = card
    }

    var body: some View {
        CardApplyWorkflow(
            productID: nil,
            title: "Local Card Face",
            initialImage: image,
            initialCard: card,
            onClose: { dismiss() }
        )
    }
}
