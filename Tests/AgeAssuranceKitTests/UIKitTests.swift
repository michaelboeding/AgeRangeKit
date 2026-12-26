#if os(iOS) && !targetEnvironment(macCatalyst)
import UIKit
import XCTest
import AgeAssuranceKit

final class UIKitTests: XCTestCase {
    @MainActor func testDelegateEntryPoint() async {
        let presenter = UIViewController()
        let delegate = RecordingDelegate()
        let task = AgeAssuranceKit.checkAge(in: presenter, policy: .disabled, delegate: delegate)
        await task.value
        XCTAssertEqual(delegate.results, [.disabled])
    }

    @MainActor func testDisabledCheckDoesNotNeedALivePresenter() async {
        let delegate = RecordingDelegate()
        let task = AgeAssuranceKit.checkAge(in: UIViewController(), policy: .disabled, delegate: delegate)
        await task.value
        XCTAssertEqual(delegate.results, [.disabled])
    }

    @MainActor func testCancelledRequestSkipsDelivery() async {
        let delegate = RecordingDelegate()
        let task = AgeAssuranceKit.checkAge(in: UIViewController(), policy: .disabled, delegate: delegate)
        task.cancel()
        await task.value
        XCTAssertTrue(delegate.results.isEmpty)
    }

    @MainActor func testDisabledDoesNotNeedAnEntitlement() async throws {
        let result = try await AgeAssuranceKit.checkAge(in: UIViewController(), policy: .disabled)
        XCTAssertEqual(result, .disabled)
    }

    @MainActor func testOptionalSheetAcceptsTintAndDoesNotRunActionOnCreation() async {
        let copy = AgeNotice(title: "Try later", message: "No connection", dismissTitle: "Done", actionTitle: "Retry")
        let sheet = AgeAssuranceKit.noticeController(copy, tint: .systemIndigo) { XCTFail() }
        XCTAssertEqual(sheet.view.tintColor, .systemIndigo)
        XCTAssertEqual(sheet.modalPresentationStyle, .pageSheet)
    }
}
#endif
