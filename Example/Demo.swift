import AgeAssuranceKit
import DeclaredAgeRange
import SwiftUI
import UIKit

@main
struct DemoApp: App {
    var body: some Scene {
        WindowGroup { DemoView() }
    }
}

private extension AgeCheckResult {
    var label: String {
        switch self {
        case .disabled: "Checks off"
        case .notApplicable: "Outside scope"
        case .notShared: "No range shared"
        case .shared: "Range received"
        case .unavailable: "Check unavailable"
        }
    }
}

private extension AgeNotice {
    static let temporary = AgeNotice(
        title: "Check unavailable",
        message: "We couldn’t get your age range. Try again later.",
        systemImage: "lock.shield", dismissTitle: "Not Now", actionTitle: "Try Again"
    )
}

private extension AgeNoticeStyle {
    static let ocean = AgeNoticeStyle(
        tint: UIColor(red: 0.45, green: 0.90, blue: 0.83, alpha: 1),
        background: UIColor(red: 0.06, green: 0.18, blue: 0.23, alpha: 1),
        titleColor: .white, messageColor: .white.withAlphaComponent(0.85),
        actionTextColor: .black, centered: false
    )
}

private struct DemoView: View {
    @Environment(\.requestAgeRange) private var requestAgeRange
    @State private var status = "Checks off"
    @State private var preview: Preview? = ProcessInfo.processInfo.arguments.contains("-previewNotice")
        ? .temporary : nil
    @State private var custom = ProcessInfo.processInfo.arguments.contains("-customStyle")
    private var style: AgeNoticeStyle { custom ? .ocean : AgeNoticeStyle() }
    @State private var retry = false
    @State private var requestID = 0

    enum Preview: String, Identifiable {
        case temporary, declined
        var id: Self { self }
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Label(status, systemImage: "lock.shield")
                    Toggle("Custom style", isOn: $custom)
                } footer: {
                    Text("This demo uses sample data. It never requests your age range.")
                }
                Section("SwiftUI") {
                    Button("Temporary error") { preview = .temporary }
                    Button("Sharing declined") { preview = .declined }
                }
                Section("UIKit") {
                    UIKitButton(style: style).frame(minHeight: 44)
                }
            }
            .navigationTitle("AgeRangeKit")
        }
        .task(id: requestID) {
            do {
                let result = try await AgeAssuranceKit.checkAge(using: requestAgeRange, policy: .disabled)
                status = result.label
            } catch is CancellationError {
                return
            } catch {
                status = "Check unavailable"
            }
        }
        .sheet(item: $preview, onDismiss: {
            if retry {
                retry = false
                requestID += 1
            }
        }) { item in
            switch item {
            case .temporary:
                AgeNoticeView(.temporary, style: style) {
                    retry = true
                    preview = nil
                }
            case .declined:
                AgeNoticeView(AgeNotice(
                    title: "No range shared",
                    message: "You can keep using the rest of the app.",
                    systemImage: "hand.raised", dismissTitle: "Done"
                ), style: style)
            }
        }
    }
}

private struct UIKitButton: UIViewControllerRepresentable {
    let style: AgeNoticeStyle
    func makeUIViewController(context: Context) -> ExampleViewController { ExampleViewController() }
    func updateUIViewController(_ controller: ExampleViewController, context: Context) {
        controller.style = style
    }
}

final class ExampleViewController: UIViewController, AgeAssuranceDelegate {
    var style = AgeNoticeStyle()
    private var request: Task<Void, Never>?
    private let button = UIButton(type: .system)

    override func loadView() {
        button.setTitle("Temporary error", for: .normal)
        button.contentHorizontalAlignment = .leading
        button.addTarget(self, action: #selector(preview), for: .touchUpInside)
        view = button
    }

    @objc private func preview() {
        let sheet = AgeAssuranceKit.noticeController(.temporary, style: style) { [weak self] in
            self?.retry()
        }
        present(sheet, animated: true)
    }

    private func retry() {
        request?.cancel()
        request = AgeAssuranceKit.checkAge(in: self, policy: .disabled, delegate: self)
    }

    func ageCheckDidFinish(_ result: AgeCheckResult) {
        button.setTitle(result.label, for: .normal)
    }

    override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
        request?.cancel()
    }
}
