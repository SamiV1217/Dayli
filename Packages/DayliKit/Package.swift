// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "DayliKit",
    platforms: [.iOS(.v17)],
    products: [
        .library(
            name: "DayliKit",
            targets: ["DayliCore", "DayliDesignSystem", "DayliDrawing", "DayliFeatures"]
        ),
    ],
    targets: [
        // Models, persistence, asset files and the sync seam. No UI.
        .target(name: "DayliCore"),

        // Brand colors, fonts and shared components.
        .target(
            name: "DayliDesignSystem",
            resources: [.process("Resources")]
        ),

        // PencilKit canvas wrapper and drawing file storage.
        .target(
            name: "DayliDrawing",
            dependencies: ["DayliCore", "DayliDesignSystem"]
        ),

        // Screens, grouped by feature.
        .target(
            name: "DayliFeatures",
            dependencies: ["DayliCore", "DayliDesignSystem", "DayliDrawing"]
        ),

        .testTarget(
            name: "DayliCoreTests",
            dependencies: ["DayliCore"]
        ),
    ]
)
