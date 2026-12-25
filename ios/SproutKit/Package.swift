// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "SproutKit",
    platforms: [.iOS(.v18), .macOS(.v15)],
    products: [
        .library(name: "SproutKit", targets: ["Content", "QuizRules"])
    ],
    targets: [
        .target(name: "Content"),
        .target(name: "QuizRules", dependencies: ["Content"]),
        .testTarget(name: "ContentTests", dependencies: ["Content"]),
        .testTarget(name: "QuizRulesTests", dependencies: ["QuizRules"]),
    ]
)
