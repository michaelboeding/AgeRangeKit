#if os(iOS) && !targetEnvironment(macCatalyst)
@preconcurrency import DeclaredAgeRange
import UIKit

extension AgeAssuranceKit {
    /// Keep the returned task to cancel delivery when the screen or user changes.
    @discardableResult
    public static func checkAge(
        in presenter: UIViewController,
        policy: AgeCheckPolicy,
        delegate: any AgeAssuranceDelegate
    ) -> Task<Void, Never> {
        deliver(to: delegate) { [weak presenter] in
            if policy == .disabled { return .disabled }
            guard let presenter else { return .unavailable(.presenterUnavailable) }
            return try await checkAge(in: presenter, policy: policy)
        }
    }

    /// The delegate must outlive the check. Cancel the task when the view goes away.
    @available(iOS 26.0, *)
    @discardableResult
    public static func checkAge(
        using action: DeclaredAgeRangeAction,
        policy: AgeCheckPolicy,
        delegate: any AgeAssuranceDelegate
    ) -> Task<Void, Never> {
        deliver(to: delegate) {
            try await checkAge(using: action, policy: policy)
        }
    }

    /// Present Apple's request from a visible UIKit controller.
    public static func checkAge(
        in presenter: UIViewController,
        policy: AgeCheckPolicy
    ) async throws -> AgeCheckResult {
        try Task.checkCancellation()
        guard policy != .disabled else { return .disabled }
        guard #available(iOS 26.2, *) else { return .unavailable(.unsupportedSystem) }

        return try await checkedRequest(policy: policy) { [weak presenter] in
            guard let presenter, isVisible(presenter), presenter.presentedViewController == nil
            else { return .unavailable(.presenterUnavailable) }

            let response = try await AgeRangeService.shared.requestAgeRange(
                ageGates: 13, 16, 18, in: presenter
            )
            guard isVisible(presenter) else { return .unavailable(.presenterUnavailable) }
            return translate(response)
        }
    }

    private static func isVisible(_ presenter: UIViewController) -> Bool {
        guard let window = presenter.viewIfLoaded?.window, !window.isHidden,
              !presenter.isBeingDismissed, !presenter.isMovingFromParent else { return false }
        return window.windowScene?.activationState == .foregroundActive
    }

    /// Pass the requestAgeRange action from the current SwiftUI environment.
    @available(iOS 26.0, *)
    public static func checkAge(
        using action: DeclaredAgeRangeAction,
        policy: AgeCheckPolicy
    ) async throws -> AgeCheckResult {
        try Task.checkCancellation()
        guard policy != .disabled else { return .disabled }
        guard #available(iOS 26.2, *) else { return .unavailable(.unsupportedSystem) }
        return try await checkedRequest(policy: policy) {
            let response = try await action(ageGates: 13, 16, 18)
            return translate(response)
        }
    }

    @available(iOS 26.2, *)
    private static func checkedRequest(
        policy: AgeCheckPolicy,
        request: () async throws -> ProviderResponse
    ) async throws -> AgeCheckResult {
        try await coordinator.check(
            policy: policy,
            eligible: {
                guard try await AgeRangeService.shared.isEligibleForAgeFeatures else { return false }
                // Older SDKs expose only the broader eligibility flag.
                #if compiler(>=6.3)
                if #available(iOS 26.4, *) {
                    let features = try await AgeRangeService.shared.requiredRegulatoryFeatures
                    return features.contains(.declaredAgeRangeRequired)
                }
                #endif
                return true
            },
            request: request,
            classify: { error in
                switch error {
                case AgeRangeService.Error.notAvailable: return .serviceUnavailable
                case AgeRangeService.Error.invalidRequest: return .invalidRequest
                default: return .unexpected
                }
            }
        )
    }

    @available(iOS 26.2, *)
    private static func translate(_ response: AgeRangeService.Response) -> ProviderResponse {
        switch response {
        case .declinedSharing:
            return .declined
        case let .sharing(range):
            return .range(lower: range.lowerBound, upper: range.upperBound)
        @unknown default:
            return .unavailable(.invalidResponse)
        }
    }
}
#endif
