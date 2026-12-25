#if os(iOS) && !targetEnvironment(macCatalyst)
import SwiftUI
import UIKit

/// Text and SF Symbol for an optional app-owned feature notice. Supply localized copy.
public struct AgeNotice: Sendable, Equatable {
    public let title: String
    public let message: String
    public let systemImage: String
    public let dismissTitle: String
    public let actionTitle: String?

    public init(
        title: String,
        message: String,
        systemImage: String = "person.crop.circle.badge.questionmark",
        dismissTitle: String,
        actionTitle: String? = nil
    ) {
        self.title = title
        self.message = message
        self.systemImage = systemImage
        self.dismissTitle = dismissTitle
        self.actionTitle = actionTitle
    }
}

/// Present with .sheet. This never requests a signal and never displays an age or a birthday.
public struct AgeNoticeView: View {
    @Environment(\.dismiss) private var dismiss
    private let notice: AgeNotice
    private let action: (() -> Void)?

    /// The action is optional. Dismiss the sheet from your handler before retrying.
    public init(_ notice: AgeNotice, onAction: (() -> Void)? = nil) {
        self.notice = notice
        self.action = onAction
    }

    public var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                Image(systemName: notice.systemImage)
                    .font(.system(size: 48))
                    .foregroundStyle(.tint)
                    .accessibilityHidden(true)
                Text(verbatim: notice.title)
                    .font(.title2.bold())
                    .accessibilityAddTraits(.isHeader)
                Text(verbatim: notice.message)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                if let label = notice.actionTitle, let action {
                    Button(action: action) {
                        Text(verbatim: label).frame(maxWidth: .infinity, minHeight: 32)
                    }
                    .buttonStyle(.borderedProminent)
                    .buttonBorderShape(.capsule)
                    .controlSize(.large)
                    .padding(.top, 4)
                }
                Button { dismiss() } label: {
                    Text(verbatim: notice.dismissTitle).frame(maxWidth: .infinity, minHeight: 44)
                }
            }
            .multilineTextAlignment(.center)
            .padding(.horizontal, 24)
            .padding(.vertical, 32)
            .frame(maxWidth: .infinity)
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }
}

extension AgeAssuranceKit {
    /// UIKit equivalent. A retry callback runs after dismissal, when the presenter is available.
    public static func noticeController(
        _ notice: AgeNotice,
        tint: UIColor? = nil,
        onAction: (() -> Void)? = nil
    ) -> UIViewController {
        let controller = UIHostingController(rootView: AgeNoticeView(notice))
        if let onAction {
            controller.rootView = AgeNoticeView(notice) { [weak controller] in
                controller?.dismiss(animated: true, completion: onAction)
            }
        }
        if let tint { controller.view.tintColor = tint }
        controller.modalPresentationStyle = .pageSheet
        controller.sheetPresentationController?.detents = [.medium(), .large()]
        controller.sheetPresentationController?.prefersGrabberVisible = true
        return controller
    }
}
#endif
