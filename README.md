# AgeAssuranceKit for Swift

Request an age range through Apple’s Declared Age Range framework. UIKit and SwiftUI share one result type and an optional sheet for messages your app displays.

[When to use it](docs/WHY.md) · [Example app](Example/Demo.swift) · [Kotlin version](https://github.com/michaelboeding/AgeAssuranceKit-Android) · [MIT](LICENSE)

## Install

In Xcode 26.2 or later, choose **File → Add Package Dependencies**, enter the URL below and link **AgeAssuranceKit** at **0.2.0**.

```text
https://github.com/michaelboeding/AgeAssuranceKit-Swift.git
```

The package supports iOS 16+. Live checks require iOS 26.2+ and a supported region. Add **Declared Age Range** under **Signing & Capabilities** on the app target. Verify that the signed app has the `com.apple.developer.declared-age-range` entitlement.

## Use a delegate

Call from a visible screen. Pass `inScope: true` only when your app is required to request a signal. The disabled policy skips all platform calls.

```swift
import AgeAssuranceKit
import UIKit

final class AccountViewController: UIViewController, AgeAssuranceDelegate {
    private var request: Task<Void, Never>?
    private(set) var result: AgeCheckResult?

    func checkAge(inScope: Bool) {
        request?.cancel()
        result = nil
        let policy: AgeCheckPolicy = inScope ? .requiredForEligibleUsers : .disabled
        request = AgeAssuranceKit.checkAge(in: self, policy: policy, delegate: self)
    }

    func ageCheckDidFinish(_ result: AgeCheckResult) {
        self.result = result
    }

    override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
        request?.cancel()
    }
}
```

Each request holds its delegate weakly and delivers at most one result on the main actor. Keep the delegate alive. Cancel the task and clear the previous result when accounts change. Cancellation stops delivery and may leave an Apple prompt onscreen.

## SwiftUI and async calls

In an iOS 26.2+ view, import `DeclaredAgeRange` and read `@Environment(\.requestAgeRange) private var requestAgeRange`. Pass that action to either overload. Use a class such as your view model as the delegate.

```swift
let task = AgeAssuranceKit.checkAge(using: requestAgeRange, policy: policy, delegate: model)
```

To await a result directly, omit the delegate and call `try await AgeAssuranceKit.checkAge(using: requestAgeRange, policy: policy)`. UIKit supports the same pattern with `in: presenter`. The async calls throw on cancellation.

## Results

| Result | Meaning |
| --- | --- |
| `.disabled` | Your app skipped the check. |
| `.notApplicable` | Apple’s eligibility check ruled out a request. |
| `.shared(let range)` | Read `lowerBound`, `upperBound` and the optional `band`. |
| `.notShared` | The user declined to share. |
| `.unavailable(let issue)` | The check could not finish. An overlapping request returns `.inProgress`. |

Only `.shared` provides age information. The kit requests gates at 13, 16 and 18. A range spanning multiple bands keeps its original bounds and has a `nil` band. The kit never stores the result.

iOS 26.2+ exposes `isEligibleForAgeFeatures`. When both the SDK and device support iOS 26.4+ with Swift 6.3+, the kit also checks `.declaredAgeRangeRequired`. Earlier combinations rely on the broader eligibility check. Review [Apple’s regional requirements](https://developer.apple.com/support/age-assurance/) before enabling checks.

## Preview and test

<img src="docs/notice.png" width="260" alt="The demo’s optional retry sheet on iPhone">

Apple controls the system prompt. The [demo](Example/Demo.swift) uses sample data to show a separate, optional retry sheet. Use `AgeNoticeView` in SwiftUI or `AgeAssuranceKit.noticeController(_:tint:onAction:)` in UIKit. Supply localized text and retry after dismissal.

Run **Demo** from [Example/Demo.xcodeproj](Example/Demo.xcodeproj) on an iOS 26.2+ simulator. Use an installed simulator name below. Test real responses in a signed app with [Apple’s sandbox](https://developer.apple.com/documentation/storekit/testing-age-assurance-in-sandbox).

```sh
swift test
xcodebuild -scheme AgeAssuranceKit -destination 'platform=iOS Simulator,name=iPhone 17 Pro' test
```
