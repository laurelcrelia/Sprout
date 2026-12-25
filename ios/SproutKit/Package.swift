// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "SproutKit",
    platforms: [.iOS(.v18), .macOS(.v15)],
    products: [
        .library(name: "SproutKit", targets: ["Content", "QuizRules", "PlayerProgress"])
    ],
    targets: [
        .target(name: "Content"),
        .target(name: "QuizRules", dependencies: ["Content"]),
        // Not called Progress, because Foundation already has a type with that name.
        .target(name: "PlayerProgress", dependencies: ["Content"]),
        .testTarget(name: "ContentTests", dependencies: ["Content"]),
        .testTarget(name: "QuizRulesTests", dependencies: ["QuizRules"]),
        .testTarget(name: "PlayerProgressTests", dependencies: ["PlayerProgress"]),
    ]
)
