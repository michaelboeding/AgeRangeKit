#if os(iOS) && !targetEnvironment(macCatalyst)
import SwiftUI
import UIKit

/// Pass localized text and an SF Symbol name.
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

/// All colors inherit the system appearance unless overridden.
public struct AgeNoticeStyle: Sendable {
    public enum Icon: Sendable {
        case automatic
        case hidden
        case image(UIImage)
    }

    public var tint: UIColor?
    public var background: UIColor?
    public var titleColor: UIColor?
    public var messageColor: UIColor?
    public var actionTextColor: UIColor?
    public var icon: Icon
    public var centered: Bool
    public var showsGrabber: Bool

    public init(
        tint: UIColor? = nil, background: UIColor? = nil,
        titleColor: UIColor? = nil, messageColor: UIColor? = nil,
        actionTextColor: UIColor? = nil, icon: Icon = .automatic,
        centered: Bool = true, showsGrabber: Bool = true
    ) {
        self.tint = tint
        self.background = background
        self.titleColor = titleColor
        self.messageColor = messageColor
        self.actionTextColor = actionTextColor
        self.icon = icon
        self.centered = centered
        self.showsGrabber = showsGrabber
    }
}

/// A SwiftUI sheet for explaining a check result.
public struct AgeNoticeView: View {
    @Environment(\.dismiss) private var dismiss
    private let notice: AgeNotice
    private let style: AgeNoticeStyle
    private let action: (() -> Void)?

    /// Dismiss the sheet before retrying.
    public init(_ notice: AgeNotice, onAction: (() -> Void)? = nil) {
        self.init(notice, style: AgeNoticeStyle(), onAction: onAction)
    }

    public init(_ notice: AgeNotice, style: AgeNoticeStyle, onAction: (() -> Void)? = nil) {
        self.notice = notice
        self.style = style
        self.action = onAction
    }

    public var body: some View {
        if let tint = style.tint {
            content.tint(Color(uiColor: tint))
        } else {
            content
        }
    }

    @ViewBuilder private var icon: some View {
        switch style.icon {
        case .automatic:
            Image(systemName: notice.systemImage)
                .font(.system(size: 48))
                .foregroundStyle(.tint)
        case .image(let image):
            Image(uiImage: image).resizable().scaledToFit().frame(width: 48, height: 48)
        case .hidden:
            EmptyView()
        }
    }

    private var content: some View {
        ScrollView {
            VStack(alignment: style.centered ? .center : .leading, spacing: 16) {
                icon.accessibilityHidden(true)
                Text(verbatim: notice.title)
                    .foregroundStyle(style.titleColor.map(Color.init(uiColor:)) ?? .primary)
                    .font(.title2.bold())
                    .accessibilityAddTraits(.isHeader)
                Text(verbatim: notice.message)
                    .foregroundStyle(style.messageColor.map(Color.init(uiColor:)) ?? .secondary)
                    .fixedSize(horizontal: false, vertical: true)
                if let label = notice.actionTitle, let action {
                    Button(action: action) {
                        Text(verbatim: label)
                            .foregroundColor(style.actionTextColor.map(Color.init(uiColor:)))
                            .frame(maxWidth: .infinity, minHeight: 32)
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
            .multilineTextAlignment(style.centered ? .center : .leading)
            .padding(.horizontal, 24)
            .padding(.vertical, 32)
            .frame(maxWidth: .infinity)
        }
        .background {
            if let color = style.background { Color(uiColor: color).ignoresSafeArea() }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(style.showsGrabber ? .visible : .hidden)
    }
}

extension AgeAssuranceKit {
    /// UIKit equivalent. A retry callback runs after dismissal, when the presenter is available.
    public static func noticeController(
        _ notice: AgeNotice,
        tint: UIColor? = nil,
        onAction: (() -> Void)? = nil
    ) -> UIViewController {
        noticeController(notice, style: AgeNoticeStyle(tint: tint), onAction: onAction)
    }

    public static func noticeController(
        _ notice: AgeNotice,
        style: AgeNoticeStyle,
        onAction: (() -> Void)? = nil
    ) -> UIViewController {
        let controller = UIHostingController(rootView: AgeNoticeView(notice, style: style))
        if let onAction {
            controller.rootView = AgeNoticeView(notice, style: style) { [weak controller] in
                controller?.dismiss(animated: true, completion: onAction)
            }
        }
        if let tint = style.tint { controller.view.tintColor = tint }
        if let background = style.background { controller.view.backgroundColor = background }
        controller.modalPresentationStyle = .pageSheet
        controller.sheetPresentationController?.detents = [.medium(), .large()]
        controller.sheetPresentationController?.prefersGrabberVisible = style.showsGrabber
        return controller
    }
}
#endif
