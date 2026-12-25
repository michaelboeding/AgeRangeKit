import AgeAssuranceKit
import DeclaredAgeRange
import SwiftUI
import UIKit

@main
struct DemoApp: App {
    var body: some Scene {
        WindowGroup { Playground() }
    }
}

private struct Playground: View {
    // Keep the public demo offline. Change only after adding the entitlement and confirming scope.
    let policy: AgeCheckPolicy = .disabled
    @Environment(\.requestAgeRange) private var requestAgeRange
    @State private var result: AgeCheckResult?
    @State private var showNotice = ProcessInfo.processInfo.arguments.contains("-previewNotice")
    @State private var retry = false
    @State private var requestID = 0
    @State private var sample = 1

    private var status: String {
        switch result {
        case .disabled: "Checks are off"
        case .notApplicable: "Outside scope"
        case .notShared: "Range not shared"
        case .shared: "Range received"
        case .unavailable: "Check unavailable"
        case nil: "Checking…"
        }
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Label(status, systemImage: "lock.shield")
                        .font(.headline)
                        .foregroundStyle(.indigo)
                    Text("The demo starts with live requests disabled. Preview the app’s response with sample data.")
                        .foregroundStyle(.secondary)
                } header: { Text("System check") }

                Section {
                    Picker("Scenario", selection: $sample) {
                        Text("Temporary error").tag(1)
                        Text("Sharing declined").tag(2)
                        Text("Age range received").tag(3)
                    }
                    Button("Preview in SwiftUI") {
                        if sample == 3 { result = .shared(SharedAgeRange(lowerBound: 13, upperBound: 15)!) }
                        else { showNotice = true }
                    }
                    UIKitButton()
                        .frame(minHeight: 46)
                } header: { Text("Explore outcomes") }
                  footer: { Text("A range can be handled silently. The UIKit example always previews a temporary error.") }
            }
            .navigationTitle("AgeAssuranceKit")
        }
        .tint(.indigo)
        .task(id: requestID) {
            do {
                result = try await AgeAssuranceKit.checkAge(using: requestAgeRange, policy: policy)
            } catch is CancellationError {
                return
            } catch {
                result = .unavailable(.unexpected)
            }
        }
        .sheet(isPresented: $showNotice, onDismiss: {
            if retry {
                retry = false
                requestID += 1
            }
        }) {
            if sample == 2 {
                AgeNoticeView(AgeNotice(
                    title: "Age range not shared",
                    message: "You can continue using the rest of the app.",
                    systemImage: "hand.raised", dismissTitle: "Done"
                ))
            } else {
                AgeNoticeView(.temporary) {
                    retry = true
                    showNotice = false
                }
            }
        }
    }
}

extension AgeNotice {
    static let temporary = AgeNotice(
        title: "Check unavailable",
        message: "We couldn’t get your age range. You can try again or continue with other features.",
        systemImage: "lock.shield", dismissTitle: "Not Now", actionTitle: "Try Again"
    )
}

private struct UIKitButton: UIViewControllerRepresentable {
    func makeUIViewController(context: Context) -> ExampleViewController { ExampleViewController() }
    func updateUIViewController(_ uiViewController: ExampleViewController, context: Context) {}
}

/// An ordinary UIKit controller hosting the same notice independently of SwiftUI.
final class ExampleViewController: UIViewController {
    private var check: Task<Void, Never>?

    override func loadView() {
        let button = UIButton(type: .system)
        button.setTitle("Preview in UIKit", for: .normal)
        button.contentHorizontalAlignment = .leading
        button.addTarget(self, action: #selector(preview), for: .touchUpInside)
        view = button
    }

    @objc private func preview() {
        let sheet = AgeAssuranceKit.noticeController(.temporary, tint: .systemIndigo) { [weak self] in
            self?.retry()
        }
        present(sheet, animated: true)
    }

    private func retry() {
        check?.cancel()
        check = Task { [weak self] in
            guard let self else { return }
            do {
                let response = try await AgeAssuranceKit.checkAge(in: self, policy: .disabled)
                guard !Task.isCancelled else { return }
                if response == .disabled { (view as? UIButton)?.setTitle("Checks are off • Preview again", for: .normal) }
            } catch is CancellationError {
                return
            } catch {
                // A real app can show a localized error without logging system details.
            }
        }
    }
}
