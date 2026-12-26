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

private struct DemoView: View {
    @Environment(\.requestAgeRange) private var requestAgeRange
    @State private var status = "Checks off"
    @State private var preview: Preview? = ProcessInfo.processInfo.arguments.contains("-previewNotice")
        ? .temporary : nil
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
                } footer: {
                    Text("This demo uses sample data. It never requests your age range.")
                }
                Section("SwiftUI") {
                    Button("Temporary error") { preview = .temporary }
                    Button("Sharing declined") { preview = .declined }
                }
                Section("UIKit") {
                    UIKitButton().frame(minHeight: 44)
                }
            }
            .navigationTitle("AgeAssuranceKit")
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
                AgeNoticeView(.temporary) {
                    retry = true
                    preview = nil
                }
            case .declined:
                AgeNoticeView(AgeNotice(
                    title: "No range shared",
                    message: "You can keep using the rest of the app.",
                    systemImage: "hand.raised", dismissTitle: "Done"
                ))
            }
        }
    }
}

private struct UIKitButton: UIViewControllerRepresentable {
    func makeUIViewController(context: Context) -> ExampleViewController { ExampleViewController() }
    func updateUIViewController(_ controller: ExampleViewController, context: Context) {}
}

final class ExampleViewController: UIViewController, AgeAssuranceDelegate {
    private var request: Task<Void, Never>?
    private let button = UIButton(type: .system)

    override func loadView() {
        button.setTitle("Temporary error", for: .normal)
        button.contentHorizontalAlignment = .leading
        button.addTarget(self, action: #selector(preview), for: .touchUpInside)
        view = button
    }

    @objc private func preview() {
        let sheet = AgeAssuranceKit.noticeController(.temporary) { [weak self] in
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
