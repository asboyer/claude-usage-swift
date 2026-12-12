// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "ClaudeUsageCore",
    platforms: [
        .macOS(.v13)
    ],
    products: [
        .library(
            name: "ClaudeUsageCore",
            targets: ["ClaudeUsageCore"]
        )
    ],
    targets: [
        .target(
            name: "ClaudeUsageCore",
            path: "src",
            exclude: [
                "main.swift",
                "AppConstants.swift",
                "ClaudeUsage.swift",
                "AppDelegate+MenuAndRefresh.swift",
                "AppDelegate+Updater.swift",
                "TimeFormatting.swift",
                "SoundPlayback.swift",
                "api",
                "graph",
                "history"
            ],
            sources: [
                "UsageCore.swift", "CodexUsageCore.swift", "CodexOverageCore.swift", "OpencodeUsageCore.swift",
                "KeychainCredentials.swift", "CursorCredentials.swift", "UsageBreakdownCore.swift", "SpendHistoryCore.swift",
                "ClaudeCodeTranscripts.swift", "UpdateCore.swift",
            ]
        ),
        .testTarget(
            name: "ClaudeUsageCoreTests",
            dependencies: ["ClaudeUsageCore"],
            path: "tests/ClaudeUsageCoreTests"
        )
    ]
)
