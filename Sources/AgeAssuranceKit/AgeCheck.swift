/// The app owner determines coverage. A platform flag alone cannot determine your obligations.
public enum AgeCheckPolicy: Sendable, Equatable {
    /// Bypass all platform calls.
    case disabled
    /// Enable only for an in-scope app and situation. The kit still checks system eligibility.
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

    /// A convenience classification only when the entire range fits one band.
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

/// No accounts, caching, or persistence. Call once from the visible scene at the appropriate time.
@MainActor
public enum AgeAssuranceKit {
    static let coordinator = RequestCoordinator()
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
