public enum AgeCheckPolicy: Sendable, Equatable {
    /// Bypass all platform calls.
    case disabled
    /// Check system eligibility first. Use only when your app is in scope.
    case requiredForEligibleUsers
}

public enum AgeBand: Sendable, Equatable {
    case under13, from13To15, from16To17, adult
}

/// The provider's original bounds. Regions can supply other ranges even with 13/16/18 gates.
public struct SharedAgeRange: Sendable, Equatable {
    public let lowerBound: Int?
    public let upperBound: Int?

    /// Reject an empty or contradictory response. Never interpret missing data as 18+.
    public init?(lowerBound: Int?, upperBound: Int?) {
        guard lowerBound != nil || upperBound != nil,
              (lowerBound ?? 0) >= 0, (upperBound ?? Int.max) >= (lowerBound ?? 0)
        else { return nil }
        self.lowerBound = lowerBound
        self.upperBound = upperBound
    }

    /// Nil if the range crosses a band boundary.
    public var band: AgeBand? {
        let low = lowerBound ?? 0
        let high = upperBound ?? Int.max
        if low >= 18 { return .adult }
        if high < 13 { return .under13 }
        if low >= 13 && high < 16 { return .from13To15 }
        if low >= 16 && high < 18 { return .from16To17 }
        return nil
    }
}

public enum AgeCheckIssue: Sendable, Equatable {
    case unsupportedSystem
    case presenterUnavailable
    case serviceUnavailable
    case invalidRequest
    case invalidResponse
    case inProgress
    case unexpected
}

/// Only a shared range provides age information. Cancellation is thrown separately.
public enum AgeCheckResult: Sendable, Equatable {
    case disabled
    case notApplicable
    case notShared
    case shared(SharedAgeRange)
    case unavailable(AgeCheckIssue)
}

/// Receives one completed check on the main actor. The kit holds the delegate weakly.
@MainActor
public protocol AgeAssuranceDelegate: AnyObject {
    func ageCheckDidFinish(_ result: AgeCheckResult)
}

@MainActor
public enum AgeAssuranceKit {
    static let coordinator = RequestCoordinator()

    static func deliver(
        to delegate: any AgeAssuranceDelegate,
        operation: @escaping @MainActor () async throws -> AgeCheckResult
    ) -> Task<Void, Never> {
        Task { @MainActor [weak delegate] in
            guard delegate != nil, !Task.isCancelled else { return }
            let result: AgeCheckResult
            do {
                result = try await operation()
            } catch is CancellationError {
                return
            } catch {
                result = .unavailable(.unexpected)
            }
            guard !Task.isCancelled else { return }
            delegate?.ageCheckDidFinish(result)
        }
    }
}

enum ProviderResponse: Equatable, Sendable {
    case declined
    case range(lower: Int?, upper: Int?)
    case unavailable(AgeCheckIssue)
}

/// Reject overlapping presentations instead of forwarding one user's result to another caller.
@MainActor
final class RequestCoordinator {
    private var running = false

    func check(
        policy: AgeCheckPolicy,
        eligible: () async throws -> Bool,
        request: () async throws -> ProviderResponse,
        classify: (any Error) -> AgeCheckIssue = { _ in .unexpected }
    ) async throws -> AgeCheckResult {
        try Task.checkCancellation()
        guard policy != .disabled else { return .disabled }
        guard !running else { return .unavailable(.inProgress) }
        running = true
        defer { running = false }
        do {
            let applicable = try await eligible()
            try Task.checkCancellation()
            guard applicable else { return .notApplicable }
            let response = try await request()
            try Task.checkCancellation()
            switch response {
            case .declined:
                return .notShared
            case let .unavailable(issue):
                return .unavailable(issue)
            case let .range(lower, upper):
                guard let range = SharedAgeRange(lowerBound: lower, upperBound: upper) else {
                    return .unavailable(.invalidResponse)
                }
                return .shared(range)
            }
        } catch is CancellationError {
            throw CancellationError()
        } catch {
            try Task.checkCancellation()
            return .unavailable(classify(error))
        }
    }
}
