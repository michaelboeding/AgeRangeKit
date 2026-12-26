import XCTest
@testable import AgeAssuranceKit

@MainActor
final class RecordingDelegate: AgeAssuranceDelegate {
    private(set) var results: [AgeCheckResult] = []

    func ageCheckDidFinish(_ result: AgeCheckResult) {
        results.append(result)
    }
}

final class AgeCheckTests: XCTestCase {
    @MainActor func testEachCheckHasItsOwnDelegate() async throws {
        let first = RecordingDelegate()
        let second = RecordingDelegate()
        let range = try XCTUnwrap(SharedAgeRange(lowerBound: 13, upperBound: 15))
        let a = AgeAssuranceKit.deliver(to: first) { .shared(range) }
        let b = AgeAssuranceKit.deliver(to: second) { .notShared }
        await a.value
        await b.value
        XCTAssertEqual(first.results, [.shared(range)])
        XCTAssertEqual(second.results, [.notShared])
    }

    @MainActor func testReleasedDelegateSkipsRequest() async throws {
        var owner: RecordingDelegate? = RecordingDelegate()
        let task = AgeAssuranceKit.deliver(to: try XCTUnwrap(owner)) {
            XCTFail("A check started after its owner disappeared")
            return .disabled
        }
        owner = nil
        await task.value
    }

    @MainActor func testCancelWhileProviderIsRunning() async {
        let delegate = RecordingDelegate()
        let task = AgeAssuranceKit.deliver(to: delegate) {
            withUnsafeCurrentTask { $0?.cancel() }
            return .notShared
        }
        await task.value
        XCTAssertTrue(delegate.results.isEmpty)
    }

    @MainActor func testProviderCancellationSkipsCallback() async {
        let delegate = RecordingDelegate()
        await AgeAssuranceKit.deliver(to: delegate) { throw CancellationError() }.value
        XCTAssertTrue(delegate.results.isEmpty)
    }

    @MainActor func testFailureReturnsOneIssue() async {
        struct Failure: Error {}
        let delegate = RecordingDelegate()
        await AgeAssuranceKit.deliver(to: delegate) { throw Failure() }.value
        XCTAssertEqual(delegate.results, [.unavailable(.unexpected)])
    }

    func testStandardBands() {
        let examples: [(Int?, Int?, AgeBand)] = [
            (nil, 12, .under13), (0, 12, .under13), (13, 15, .from13To15),
            (16, 17, .from16To17), (18, nil, .adult)
        ]
        for (lower, upper, expected) in examples {
            XCTAssertEqual(SharedAgeRange(lowerBound: lower, upperBound: upper)?.band, expected)
        }
    }

    func testOverlappingRangesKeepOriginalBounds() throws {
        for (low, high) in [(13, 17), (16, 18), (0, 13)] {
            let value = try XCTUnwrap(SharedAgeRange(lowerBound: low, upperBound: high))
            XCTAssertNil(value.band)
            XCTAssertEqual(value.lowerBound, low)
            XCTAssertEqual(value.upperBound, high)
        }
        XCTAssertNil(SharedAgeRange(lowerBound: 16, upperBound: nil)?.band)
    }

    func testBadDataNeverBecomesAdult() {
        XCTAssertNil(SharedAgeRange(lowerBound: nil, upperBound: nil))
        XCTAssertNil(SharedAgeRange(lowerBound: -1, upperBound: 17))
        XCTAssertNil(SharedAgeRange(lowerBound: 18, upperBound: 17))
        XCTAssertNil(SharedAgeRange(lowerBound: nil, upperBound: -1))
    }

    @MainActor func testDisabledSkipsAllCalls() async throws {
        let result = try await RequestCoordinator().check(policy: .disabled, eligible: {
            XCTFail("Unexpected eligibility check")
            return true
        }, request: { XCTFail("Unexpected request"); return .declined })
        XCTAssertEqual(result, .disabled)
    }

    @MainActor func testNoRequestOutsideEligibleRegion() async throws {
        let result = try await RequestCoordinator().check(
            policy: .requiredForEligibleUsers, eligible: { false },
            request: { XCTFail("Unexpected request"); return .declined }
        )
        XCTAssertEqual(result, .notApplicable)
    }

    @MainActor func testNoCachedResultAcrossCalls() async throws {
        let coordinator = RequestCoordinator()
        let results: [(ProviderResponse, AgeCheckResult)] = [
            (.range(lower: 18, upper: nil), .shared(try XCTUnwrap(SharedAgeRange(lowerBound: 18, upperBound: nil)))),
            (.declined, .notShared),
            (.range(lower: nil, upper: nil), .unavailable(.invalidResponse)),
            (.unavailable(.presenterUnavailable), .unavailable(.presenterUnavailable))
        ]
        for (response, expected) in results {
            let value = try await coordinator.check(policy: .requiredForEligibleUsers, eligible: { true },
                                                    request: { response })
            XCTAssertEqual(value, expected)
        }
    }

    @MainActor func testErrorsAreDistinctFromDecline() async throws {
        struct Failure: Error {}
        let result = try await RequestCoordinator().check(
            policy: .requiredForEligibleUsers, eligible: { throw Failure() },
            request: { XCTFail("Unexpected request"); return .declined },
            classify: { _ in .serviceUnavailable }
        )
        XCTAssertEqual(result, .unavailable(.serviceUnavailable))
    }

    @MainActor func testCancellationReleasesCoordinator() async throws {
        let coordinator = RequestCoordinator()
        do {
            _ = try await coordinator.check(policy: .requiredForEligibleUsers, eligible: { true },
                                            request: { throw CancellationError() })
            XCTFail("Expected cancellation")
        } catch is CancellationError {}
        let result = try await coordinator.check(policy: .requiredForEligibleUsers, eligible: { true },
                                                 request: { .declined })
        XCTAssertEqual(result, .notShared)
    }

    @MainActor func testReentrantCallDoesNotShareAResult() async throws {
        let coordinator = RequestCoordinator()
        let result = try await coordinator.check(policy: .requiredForEligibleUsers, eligible: { true }) {
            let nested = try await coordinator.check(policy: .requiredForEligibleUsers, eligible: { true },
                                                     request: { XCTFail(); return .declined })
            XCTAssertEqual(nested, .unavailable(.inProgress))
            return .declined
        }
        XCTAssertEqual(result, .notShared)
    }
}
