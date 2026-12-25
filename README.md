# AgeAssuranceKit for Swift

**Request an age range from Apple in a few lines of Swift.** Use the same result type in UIKit and SwiftUI. Your app decides what a range means for each feature.

[Why use this?](docs/WHY.md) · [Install](#install) · [UIKit](#uikit) · [SwiftUI](#swiftui) · [Example app](Example/Demo.swift) · [Android version](https://github.com/michaelboeding/AgeAssuranceKit-Android)

| Package | App support | Live checks | License |
| --- | --- | --- | --- |
| SwiftPM · 0.1.0 | iPhone and iPad · iOS 16+ | iOS 26.2+ with regional limits | [MIT](LICENSE) |

The package checks eligibility before asking for a range. It distinguishes missing data from a decline, prevents overlapping presentations and preserves unfamiliar ranges. No accounts, tracking SDKs, storage, or third-party dependencies.

> [!IMPORTANT]
> Start with `.disabled`. Only select `.requiredForEligibleUsers` after confirming a legal requirement for your app and use case. The kit cannot determine your legal obligations. A returned range can be self-declared. Never treat a missing result as proof of age.

## Install

In Xcode, choose **File → Add Package Dependencies**, enter the URL below, and add the **AgeAssuranceKit** product to your app target.

```text
https://github.com/michaelboeding/AgeAssuranceKit-Swift.git
```

Or add this to your package's `dependencies` and link the product to your target.

```swift
.package(url: "https://github.com/michaelboeding/AgeAssuranceKit-Swift.git", exact: "0.1.0")
// Target dependency
.product(name: "AgeAssuranceKit", package: "AgeAssuranceKit-Swift")
```

1. Use **Xcode 26.2 or later** with Swift 6.2 or later. Prefer the latest SDK for regional checks.
2. In the **host app** target, open **Signing & Capabilities → + Capability → Declared Age Range**. Check that the signed app includes `com.apple.developer.declared-age-range`. Your provisioning profile must support it.
3. Perform the check from a visible scene at the appropriate launch or feature boundary. Choose one entry point per presentation. Avoid loops on every appearance.

## UIKit

Call from a visible view controller, for example after its first appearance. Pass the host's policy explicitly.

```swift
import AgeAssuranceKit
import UIKit

@MainActor
func check(from presenter: UIViewController, inScope: Bool) async throws -> AgeCheckResult {
    try await AgeAssuranceKit.checkAge(
        in: presenter,
        policy: inScope ? .requiredForEligibleUsers : .disabled
    )
}
```

## SwiftUI

Use Apple's environment action in a view. Guard this view with `if #available(iOS 26.2, *)` in apps supporting earlier systems.

```swift
import AgeAssuranceKit
import DeclaredAgeRange
import SwiftUI

@available(iOS 26.2, *)
struct CheckView: View {
    @Environment(\.requestAgeRange) private var requestAgeRange
    let policy: AgeCheckPolicy
    let handle: (AgeCheckResult) -> Void

    var body: some View {
        Text("Welcome").task(id: policy) {
            do {
                let result = try await AgeAssuranceKit.checkAge(
                    using: requestAgeRange, policy: policy
                )
                handle(result)
            } catch is CancellationError {
                return
            } catch {
                handle(.unavailable(.unexpected))
            }
        }
    }
}
```

## Read the result

| Result | Meaning |
| --- | --- |
| `.disabled` | The host opted out. No platform call occurred. |
| `.notApplicable` | Apple's eligibility or regulatory feature check ruled out a request. |
| `.shared(let range)` | Use `range.lowerBound`, `range.upperBound` and the optional `range.band`. |
| `.notShared` | Apple reported declined sharing. Respect the decision. |
| `.unavailable(let issue)` | Handle unsupported OS, presentation, service, request, response, busy or unexpected failures separately. |

The package asks for gates **13, 16 and 18**. Standard bands are `.under13`, `.from13To15`, `.from16To17` and `.adult`. If a range crosses bands, `band` is nil and the original bounds remain available. Cancellation throws. Results are never cached by the kit.

**System support.** UIKit returns `.unavailable(.unsupportedSystem)` on older iOS versions when enabled. The SwiftUI action itself requires iOS 26. On iOS 26.2+ the kit checks `isEligibleForAgeFeatures`. With the standard Xcode 26.4+ toolchain and iOS 26.4+ it also checks `requiredRegulatoryFeatures` for `.declaredAgeRangeRequired`. Older toolchains have only the broader check. Your policy must account for that difference.

**Regional support varies.** Apple lists iOS 27.3+ for California's automatic sharing for new Apple Accounts created on or after January 1, 2027. [Check Apple's current region and OS table](https://developer.apple.com/support/age-assurance/). A supported API version alone does not guarantee a signal.

## Optional notice

<p align="center"><img src="docs/notice.png" alt="SwiftUI sample showing an optional retry notice in an iOS sheet" width="288"></p>

This screenshot shows the demo's own recovery message. Apple controls its permission UI. The package never shows an app notice automatically.

```swift
let notice = AgeNotice(
    title: "Check unavailable",
    message: "You can try again or continue with other features.",
    systemImage: "lock.shield",
    dismissTitle: "Not Now",
    actionTitle: "Try Again"
)
```

- **UIKit** — present `AgeAssuranceKit.noticeController(notice, tint: .systemIndigo, onAction: retry)`. The callback runs after dismissal.
- **SwiftUI** — put `AgeNoticeView(notice, onAction: retry)` in a sheet. Dismiss the sheet and retry from `onDismiss`. See [the working example](Example/Demo.swift).
- Supply localized strings. Omit the action for an informational sheet. Only offer a retry for recoverable errors.

## Run the demo and tests

Open [Example/Demo.xcodeproj](Example/Demo.xcodeproj) and run **Demo** on an iOS 26.2+ simulator. Both UI paths use sample outcomes and disabled live checks. The example requires no signing team on a simulator.

```sh
swift test
xcodebuild -scheme AgeAssuranceKit -destination 'platform=iOS Simulator,name=iPhone 17 Pro' test
```

Choose an installed simulator if the name differs. The macOS tests exercise the portable result and request logic. Simulator tests also cover UIKit. Validate the production entitlement, OS support and actual platform responses in your signed app before shipping.

[Apple's integration guide](https://developer.apple.com/documentation/declaredagerange/requesting-people-share-their-age-range-with-your-app) · [Design and legal context](docs/WHY.md) · [Report a bug](https://github.com/michaelboeding/AgeAssuranceKit-Swift/issues)

When filing an issue, use synthetic age ranges and remove account or device details.
