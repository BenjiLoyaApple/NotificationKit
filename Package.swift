// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "NotificationKit",
    platforms: [.iOS(.v17), .macCatalyst(.v17), .macOS(.v14), .visionOS(.v1)],
    products: [.library(name: "NotificationKit", targets: ["NotificationKit"])],
    targets: [
        .target(name: "NotificationKit"),
        .testTarget(name: "NotificationKitTests", dependencies: ["NotificationKit"]),
        .testTarget(
            name: "ForwardingExampleTests", dependencies: ["NotificationKit"], path: "Examples",
            exclude: ["Orders", "chat.apns", "order.apns"],
            sources: ["ForwardingAppDelegate.swift", "Tests"]
        )
    ]
)
