// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "AgeAssuranceKit",
    platforms: [.iOS(.v16), .macOS(.v13)],
    products: [
        .library(name: "AgeAssuranceKit", targets: ["AgeAssuranceKit"])
    ],
    targets: [
        .target(name: "AgeAssuranceKit"),
        .testTarget(name: "AgeAssuranceKitTests", dependencies: ["AgeAssuranceKit"])
    ]
)
