#if os(iOS) && !targetEnvironment(macCatalyst)
import SwiftUI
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

    @MainActor func testCustomSheetStyleIsScopedToOnePresentation() {
        let notice = AgeNotice(title: "Check", message: "Try later", dismissTitle: "Done", actionTitle: "Retry")
        let style = AgeNoticeStyle(
            tint: .systemTeal, background: .secondarySystemBackground,
            titleColor: .label, messageColor: .secondaryLabel, actionTextColor: .black,
            icon: .hidden, centered: false, showsGrabber: false
        )
        let sheet = AgeAssuranceKit.noticeController(notice, style: style) { XCTFail("Unexpected action") }
        XCTAssertEqual(sheet.view.tintColor, .systemTeal)
        XCTAssertEqual(sheet.view.backgroundColor, .secondarySystemBackground)
        XCTAssertEqual(sheet.sheetPresentationController?.prefersGrabberVisible, false)
        let standard = AgeAssuranceKit.noticeController(notice)
        XCTAssertEqual(standard.sheetPresentationController?.prefersGrabberVisible, true)
    }

    @MainActor func testSwiftUISheetSupportsCustomImagesAndLargeType() {
        let notice = AgeNotice(title: "Check", message: "Try later", dismissTitle: "Done")
        let style = AgeNoticeStyle(icon: .image(UIImage()))
        let view = AgeNoticeView(notice, style: style).dynamicTypeSize(.accessibility3)
        let controller = UIHostingController(rootView: view)
        let size = controller.sizeThatFits(in: CGSize(width: 320, height: 600))
        XCTAssertGreaterThan(size.height, 0)
        XCTAssertLessThanOrEqual(size.width, 320)
    }

    @MainActor func testOptionalSheetAcceptsTintAndDoesNotRunActionOnCreation() async {
        let copy = AgeNotice(title: "Try later", message: "No connection", dismissTitle: "Done", actionTitle: "Retry")
        let sheet = AgeAssuranceKit.noticeController(copy, tint: .systemIndigo) { XCTFail() }
        XCTAssertEqual(sheet.view.tintColor, .systemIndigo)
        XCTAssertEqual(sheet.modalPresentationStyle, .pageSheet)
    }
}
#endif
