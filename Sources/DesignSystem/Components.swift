import SwiftUI
import UIKit

// MARK: - Primary Button

struct PrimaryButton: View {
    private let title: String
    private let systemImage: String?
    private let isLoading: Bool
    private let isDisabled: Bool
    private let action: () -> Void

    @Environment(\.isEnabled) private var isEnabled

    init(
        _ title: String,
        systemImage: String? = nil,
        isLoading: Bool = false,
        isDisabled: Bool = false,
        action: @escaping () -> Void
    ) {
        self.title = title
        self.systemImage = systemImage
        self.isLoading = isLoading
        self.isDisabled = isDisabled
        self.action = action
    }

    private var isInactive: Bool {
        !isEnabled || isDisabled
    }

    var body: some View {
        Button(action: action) {
            ZStack {
                HStack(spacing: Tokens.Spacing.xs) {
                    if let systemImage {
                        Image(systemName: systemImage)
                            .accessibilityHidden(true)
                    }

                    Text(title)
                        .multilineTextAlignment(.center)
                }
                .opacity(isLoading ? 0 : 1)

                if isLoading {
                    ProgressView()
                        .progressViewStyle(.circular)
                        .tint(Tokens.primaryButtonFG)
                        .accessibilityHidden(true)
                }
            }
            .font(.body.weight(.semibold))
            .foregroundStyle(Tokens.primaryButtonFG)
            .padding(.horizontal, Tokens.Spacing.md)
            .padding(.vertical, Tokens.Spacing.sm)
            .frame(maxWidth: .infinity)
            .frame(minHeight: Tokens.buttonHeight)
            .background(
                Tokens.primaryButtonBG,
                in: RoundedRectangle(
                    cornerRadius: Tokens.Radius.button,
                    style: .continuous
                )
            )
            .contentShape(
                RoundedRectangle(
                    cornerRadius: Tokens.Radius.button,
                    style: .continuous
                )
            )
        }
        .buttonStyle(PressFeedbackButtonStyle())
        .opacity(isInactive ? 0.35 : 1)
        .disabled(isDisabled || isLoading)
        .accessibilityLabel(Text(title))
        .accessibilityValue(Text(isLoading ? "Processing" : ""))
    }
}

// MARK: - Secondary Button

struct SecondaryButton: View {
    private let title: String
    private let systemImage: String?
    private let isLoading: Bool
    private let isDisabled: Bool
    private let action: () -> Void

    @Environment(\.isEnabled) private var isEnabled

    init(
        _ title: String,
        systemImage: String? = nil,
        isLoading: Bool = false,
        isDisabled: Bool = false,
        action: @escaping () -> Void
    ) {
        self.title = title
        self.systemImage = systemImage
        self.isLoading = isLoading
        self.isDisabled = isDisabled
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            HStack(spacing: Tokens.Spacing.xs) {
                if let systemImage {
                    Image(systemName: systemImage)
                        .accessibilityHidden(true)
                }

                Text(title)
                    .multilineTextAlignment(.center)
            }
            .font(.body.weight(.medium))
            .foregroundStyle(Tokens.textPrimary)
            .padding(.horizontal, Tokens.Spacing.md)
            .padding(.vertical, Tokens.Spacing.sm)
            .frame(maxWidth: .infinity)
            .frame(minHeight: Tokens.buttonHeight)
            .background(
                Tokens.bgElevated,
                in: RoundedRectangle(
                    cornerRadius: Tokens.Radius.button,
                    style: .continuous
                )
            )
            .overlay {
                RoundedRectangle(
                    cornerRadius: Tokens.Radius.button,
                    style: .continuous
                )
                .strokeBorder(
                    Tokens.separator,
                    lineWidth: Tokens.hairline
                )
            }
            .contentShape(
                RoundedRectangle(
                    cornerRadius: Tokens.Radius.button,
                    style: .continuous
                )
            )
        }
        .buttonStyle(PressFeedbackButtonStyle())
        .opacity(isEnabled && !isDisabled ? 1 : 0.35)
        .disabled(isDisabled || isLoading)
        .accessibilityLabel(Text(title))
        .accessibilityValue(Text(isLoading ? "Processing" : ""))
    }
}

private struct PressFeedbackButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .opacity(configuration.isPressed ? 0.72 : 1)
            .animation(
                .easeOut(duration: 0.12),
                value: configuration.isPressed
            )
    }
}

// MARK: - Card Face

struct CardFaceView: View {
    let image: UIImage?
    let width: CGFloat

    init(image: UIImage?, width: CGFloat) {
        self.image = image
        self.width = width.isFinite ? max(0, width) : 0
    }

    private var height: CGFloat {
        Tokens.cardHeight(for: width)
    }

    private var shape: RoundedRectangle {
        RoundedRectangle(
            cornerRadius: Tokens.cardCornerRadius(for: width),
            style: .continuous
        )
    }

    var body: some View {
        ZStack {
            shape
                .fill(Tokens.bgSecondary)

            if let image {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
                    .frame(width: width, height: height)
            } else {
                Image(systemName: "creditcard")
                    .font(
                        .system(
                            size: max(1, width * 0.12),
                            weight: .regular
                        )
                    )
                    .foregroundStyle(Tokens.textTertiary)
                    .accessibilityHidden(true)
            }
        }
        .frame(width: width, height: height)
        .clipShape(shape)
        .overlay {
            shape
                .strokeBorder(
                    Tokens.separator.opacity(image == nil ? 1 : 0.4),
                    lineWidth: Tokens.hairline
                )
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(image == nil ? "No Card Face" : "Card Face"))
        .accessibilityAddTraits(.isImage)
    }
}

// MARK: - Section Header

struct SectionHeader: View {
    private let title: String
    private let actionTitle: String?
    private let action: (() -> Void)?

    init(
        _ title: String,
        actionTitle: String? = nil,
        action: (() -> Void)? = nil
    ) {
        self.title = title
        self.actionTitle = actionTitle
        self.action = action
    }

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: Tokens.Spacing.sm) {
            Text(title)
                .font(.headline)
                .foregroundStyle(Tokens.textPrimary)
                .accessibilityAddTraits(.isHeader)

            Spacer(minLength: Tokens.Spacing.xs)

            if let actionTitle, let action {
                Button(action: action) {
                    Text(actionTitle)
                        .font(.subheadline)
                        .foregroundStyle(Tokens.interactive)
                        .frame(minHeight: Tokens.minimumTapTarget)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

// MARK: - Empty State

struct EmptyStateView: View {
    private let systemImage: String
    private let title: String
    private let message: String?
    private let actionTitle: String?
    private let action: (() -> Void)?

    init(
        systemImage: String = "creditcard",
        title: String,
        message: String? = nil,
        actionTitle: String? = nil,
        action: (() -> Void)? = nil
    ) {
        self.systemImage = systemImage
        self.title = title
        self.message = message
        self.actionTitle = actionTitle
        self.action = action
    }

    var body: some View {
        StateContentView(
            systemImage: systemImage,
            title: title,
            message: message,
            actionTitle: actionTitle,
            action: action
        )
    }
}

// MARK: - Error State

struct ErrorStateView: View {
    private let title: String
    private let message: String
    private let retryTitle: String
    private let retry: (() -> Void)?
    private let secondaryTitle: String?
    private let onSecondary: (() -> Void)?

    init(
        title: String = "Unable to Load",
        message: String = "Please try again later.",
        retryTitle: String = "Retry",
        retry: (() -> Void)? = nil,
        onRetry: (() -> Void)? = nil,
        secondaryTitle: String? = nil,
        onSecondary: (() -> Void)? = nil
    ) {
        self.title = title
        self.message = message
        self.retryTitle = retryTitle
        self.retry = retry ?? onRetry
        self.secondaryTitle = secondaryTitle
        self.onSecondary = onSecondary
    }

    var body: some View {
        VStack(spacing: Tokens.Spacing.sm) {
            StateContentView(
                systemImage: "exclamationmark.circle",
                title: title,
                message: message,
                actionTitle: retry == nil ? nil : retryTitle,
                action: retry
            )
            if let secondaryTitle, let onSecondary {
                SecondaryButton(secondaryTitle, action: onSecondary)
                    .frame(maxWidth: 240)
            }
        }
    }
}

private struct StateContentView: View {
    let systemImage: String
    let title: String
    let message: String?
    let actionTitle: String?
    let action: (() -> Void)?

    var body: some View {
        VStack(spacing: Tokens.Spacing.md) {
            Image(systemName: systemImage)
                .font(.system(size: 44, weight: .light))
                .foregroundStyle(Tokens.textTertiary)
                .accessibilityHidden(true)

            VStack(spacing: Tokens.Spacing.xs) {
                Text(title)
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(Tokens.textPrimary)
                    .accessibilityAddTraits(.isHeader)

                if let message, !message.isEmpty {
                    Text(message)
                        .font(.subheadline)
                        .foregroundStyle(Tokens.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .multilineTextAlignment(.center)

            if let actionTitle, let action {
                PrimaryButton(actionTitle, action: action)
                    .frame(maxWidth: 240)
                    .padding(.top, Tokens.Spacing.xs)
            }
        }
        .padding(.horizontal, Tokens.Spacing.xl)
        .padding(.vertical, Tokens.Spacing.xxxl)
        .frame(maxWidth: .infinity)
    }
}

// MARK: - Hairline Divider

struct HairlineDivider: View {
    private let leadingInset: CGFloat
    private let trailingInset: CGFloat

    @Environment(\.displayScale) private var displayScale

    init(
        leadingInset: CGFloat = 0,
        trailingInset: CGFloat = 0
    ) {
        self.leadingInset = leadingInset
        self.trailingInset = trailingInset
    }

    var body: some View {
        Rectangle()
            .fill(Tokens.separator)
            .frame(maxWidth: .infinity)
            .frame(height: 1.0 / max(displayScale, 1.0))
            .padding(.leading, leadingInset)
            .padding(.trailing, trailingInset)
            .accessibilityHidden(true)
    }
}

// MARK: - Banner

struct Banner: View {
    enum Kind {
        case info
        case success
        case warning
        case error

        var systemImage: String {
            switch self {
            case .info:
                return "info.circle"
            case .success:
                return "checkmark.circle"
            case .warning:
                return "exclamationmark.triangle"
            case .error:
                return "exclamationmark.circle"
            }
        }
    }

    private let message: String
    private let kind: Kind
    private let actionTitle: String?
    private let action: (() -> Void)?
    private let onDismiss: (() -> Void)?

    init(
        message: String,
        actionTitle: String? = nil,
        action: (() -> Void)? = nil,
        dismiss: (() -> Void)? = nil
    ) {
        self.init(message, kind: .success, actionTitle: actionTitle, action: action, onDismiss: dismiss)
    }

    init(
        _ message: String,
        kind: Kind = .info,
        actionTitle: String? = nil,
        action: (() -> Void)? = nil,
        onDismiss: (() -> Void)? = nil
    ) {
        self.message = message
        self.kind = kind
        self.actionTitle = actionTitle
        self.action = action
        self.onDismiss = onDismiss
    }

    var body: some View {
        HStack(alignment: .top, spacing: Tokens.Spacing.sm) {
            Image(systemName: kind.systemImage)
                .font(.body)
                .foregroundStyle(Tokens.textSecondary)
                .frame(height: 22)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: Tokens.Spacing.xs) {
                Text(message)
                    .font(.subheadline)
                    .foregroundStyle(Tokens.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(minHeight: 22, alignment: .leading)

                if let actionTitle, let action {
                    Button(action: action) {
                        Text(actionTitle)
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(Tokens.interactive)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            if let onDismiss {
                Button(action: onDismiss) {
                    Image(systemName: "xmark")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(Tokens.textSecondary)
                        .frame(width: 22, height: 22)
                        .padding(11)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .padding(-11)
                .accessibilityLabel("Close")
            }
        }
        .padding(Tokens.Spacing.md)
        .background(
            Tokens.bgSecondary,
            in: RoundedRectangle(
                cornerRadius: Tokens.Radius.group,
                style: .continuous
            )
        )
    }
}
