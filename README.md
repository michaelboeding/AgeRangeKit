# AgeRangeKit

Use Apple’s Declared Age Range framework from Swift. UIKit and SwiftUI share one result type and an optional sheet for messages your app displays.

[When to use it](docs/WHY.md) · [Customize the sheet](#customize-the-sheet) · [Example app](Example/Demo.swift) · [AgeSignalsKit for Google Play](https://github.com/michaelboeding/AgeSignalsKit) · [MIT](LICENSE)

## Install

In Xcode 26.2 or later, choose **File → Add Package Dependencies**, enter the URL below and link **AgeAssuranceKit** at **0.3.0**.

```text
https://github.com/michaelboeding/AgeRangeKit.git
```

The Swift module remains `AgeAssuranceKit`. If you update the URL in `Package.swift`, use `.product(name: "AgeAssuranceKit", package: "AgeRangeKit")` in the target dependencies.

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

## Customize the sheet

<img src="docs/notice.png" width="240" alt="Default iPhone retry sheet"> <img src="docs/custom.png" width="240" alt="The same sheet with a dark background, mint accents and leading alignment">

The app’s optional notice accepts a reusable style. Apple controls the system prompt. Omit `style` for the native appearance.

```swift
let notice = AgeNotice(
    title: "Check unavailable", message: "Please try again later.",
    systemImage: "lock.shield", dismissTitle: "Done"
)
let style = AgeNoticeStyle(
    tint: .systemIndigo, background: .secondarySystemBackground,
    titleColor: .label, messageColor: .secondaryLabel, centered: false
)
```

- In SwiftUI, put `AgeNoticeView(notice, style: style)` inside `.sheet`.
- In UIKit, call `present(AgeAssuranceKit.noticeController(notice, style: style), animated: true)`.
- Use `icon: .image(logo)` with a `UIImage`, or `icon: .hidden` to omit the symbol. Set `showsGrabber: false` to hide the drag indicator.
- For a second button, supply `actionTitle` and `onAction`. Set `actionTextColor` to adjust its contrast. UIKit dismisses before calling the action. In SwiftUI, dismiss first and retry from `onDismiss`.

## Preview and test

Turn on **Custom style** in the [demo](Example/Demo.swift) to preview both interfaces with sample data. Pass localized strings in production.

Run **Demo** from [Example/Demo.xcodeproj](Example/Demo.xcodeproj) on an iOS 26.2+ simulator. Use an installed simulator name below. Test real responses in a signed app with [Apple’s sandbox](https://developer.apple.com/documentation/storekit/testing-age-assurance-in-sandbox).

```sh
swift test
xcodebuild -scheme AgeAssuranceKit -destination 'platform=iOS Simulator,name=iPhone 17 Pro' test
```
