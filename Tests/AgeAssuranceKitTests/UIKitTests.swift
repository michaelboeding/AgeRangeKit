#if os(iOS) && !targetEnvironment(macCatalyst)
import UIKit
import XCTest
import AgeAssuranceKit

final class UIKitTests: XCTestCase {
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
