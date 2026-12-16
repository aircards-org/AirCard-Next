import SwiftUI
import UIKit

enum Tokens {
    // MARK: - Colors

    static let bgPrimary = dynamicColor(
        light: 0xFFFFFF,
        dark: 0x000000
    )

    static let bgSecondary = dynamicColor(
        light: 0xF2F2F7,
        dark: 0x111111
    )

    static let bgElevated = dynamicColor(
        light: 0xFFFFFF,
        dark: 0x1C1C1E
    )

    static let textPrimary = dynamicColor(
        light: 0x111111,
        dark: 0xFFFFFF
    )

    static let textSecondary = dynamicColor(
        light: 0x626267,
        dark: 0xAAAAAF
    )

    static let textTertiary = dynamicColor(
        light: 0x8E8E93,
        dark: 0x828287
    )

    static let separator = dynamicColor(
        light: 0xDCDCE0,
        dark: 0x343436
    )

    static let primaryButtonBG = dynamicColor(
        light: 0x000000,
        dark: 0xFFFFFF
    )

    static let primaryButtonFG = dynamicColor(
        light: 0xFFFFFF,
        dark: 0x000000
    )

    static let interactive = dynamicColor(
        light: 0x0066CC,
        dark: 0x409CFF
    )

    static let destructive = dynamicColor(
        light: 0xC62828,
        dark: 0xFF6961
    )

    // MARK: - Spacing

    enum Spacing {
        static let xxs: CGFloat = 4
        static let xs: CGFloat = 8
        static let sm: CGFloat = 12
        static let md: CGFloat = 16
        static let lg: CGFloat = 20
        static let xl: CGFloat = 24
        static let xxl: CGFloat = 32
        static let xxxl: CGFloat = 40

        static let pageHorizontal: CGFloat = 20
        static let section: CGFloat = 24
        static let rowHorizontal: CGFloat = 16
        static let rowVertical: CGFloat = 12

        // Numeric aliases used by feature views.
        static let xxs4: CGFloat = 4
        static let xs8: CGFloat = 8
        static let sm12: CGFloat = 12
        static let md16: CGFloat = 16
        static let lg20: CGFloat = 20
        static let xl24: CGFloat = 24
        static let xxl32: CGFloat = 32
        static let pageHorizontal20: CGFloat = 20
        static let section24: CGFloat = 24
    }

    // MARK: - Corner Radius

    enum Radius {
        static let cardRatio: CGFloat = 0.045
        static let button: CGFloat = 12
        static let group: CGFloat = 10
        static let sheet: CGFloat = 16
        static let thumb: CGFloat = 8
    }

    // MARK: - Dimensions

    static let space4: CGFloat = 4
    static let space8: CGFloat = 8
    static let space12: CGFloat = 12
    static let space16: CGFloat = 16
    static let space20: CGFloat = 20
    static let space24: CGFloat = 24
    static let space32: CGFloat = 32
    static let radiusButton: CGFloat = 12
    static let radiusGroup: CGFloat = 10
    static let radiusSheet: CGFloat = 16
    static let radiusThumb: CGFloat = 8
    static let cardAspect: CGFloat = 1536.0 / 969.0
    static let buttonHeight: CGFloat = 50
    static let minimumTapTarget: CGFloat = 44

    static var hairline: CGFloat {
        1.0 / max(UIScreen.main.scale, 1.0)
    }

    static func cardCornerRadius(for width: CGFloat) -> CGFloat {
        max(0, width) * Radius.cardRatio
    }

    static func cardHeight(for width: CGFloat) -> CGFloat {
        max(0, width) / cardAspect
    }

    // MARK: - Dynamic Color

    private static func dynamicColor(
        light: UInt32,
        dark: UInt32
    ) -> Color {
        let color = UIColor { traits in
            let value = traits.userInterfaceStyle == .dark ? dark : light

            return UIColor(
                red: CGFloat((value >> 16) & 0xFF) / 255.0,
                green: CGFloat((value >> 8) & 0xFF) / 255.0,
                blue: CGFloat(value & 0xFF) / 255.0,
                alpha: 1.0
            )
        }

        return Color(uiColor: color)
    }
}
