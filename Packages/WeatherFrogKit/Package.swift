// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "WeatherFrogKit",
    defaultLocalization: "en",
    platforms: [.iOS(.v18), .macOS(.v15)],
    products: [
        .library(name: "WeatherFrogKit", targets: ["WeatherFrogKit"])
    ],
    targets: [
        .target(name: "WeatherFrogKit", resources: [.process("Resources/Localizable.xcstrings"), .copy("Resources/Towns.sqlite")]),
        .testTarget(name: "WeatherFrogKitTests", dependencies: ["WeatherFrogKit"]),
    ],
    swiftLanguageModes: [.v6]
)
