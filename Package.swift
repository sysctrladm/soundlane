// swift-tools-version: 5.9
import PackageDescription

var products: [Product] = [.library(name: "SoundlaneCore", targets: ["SoundlaneCore"])]
var targets: [Target] = [
    .target(name: "SoundlaneCore"),
    .testTarget(name: "SoundlaneCoreTests", dependencies: ["SoundlaneCore"])
]
#if os(macOS)
products.append(.executable(name: "Soundlane", targets: ["Soundlane"]))
targets.append(.executableTarget(name: "Soundlane", dependencies: ["SoundlaneCore"]))
#endif
let package = Package(name: "Soundlane", platforms: [.macOS(.v14)], products: products, targets: targets)
