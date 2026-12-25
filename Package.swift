// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "NLSClient",
    platforms: [.macOS(.v13)],
    targets: [.executableTarget(name: "NLSClient")]
)
