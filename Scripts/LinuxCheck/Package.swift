// swift-tools-version:5.10
// Linux-only harness: compiles Models + Services + Utilities and runs the unit tests
// against a tiny in-memory stand-in for SwiftData. Not part of the Xcode project.
import PackageDescription

let package = Package(
    name: "CashDeskLinuxCheck",
    targets: [
        .target(name: "SwiftData", path: "Sources/SwiftData"),
        .target(name: "CashDesk", dependencies: ["SwiftData"], path: "Build/CashDesk"),
        .testTarget(name: "CashDeskTests", dependencies: ["CashDesk", "SwiftData"], path: "Build/CashDeskTests")
    ]
)
