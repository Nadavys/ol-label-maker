// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "LabelMaker",
    platforms: [.macOS(.v13)],
    targets: [
        .executableTarget(
            name: "LabelMaker",
            resources: [
                .copy("Resources/OL5030.pdf"),
                .copy("Resources/OL5375.pdf"),
            ]
        )
    ]
)
