// swift-tools-version:5.9
import PackageDescription

// All logic lives here with no UIKit/SwiftUI, so it can be tested on Linux as well as on a Mac.
var targets: [Target] = [
    .target(name: "LuqmaCore", dependencies: [.target(name: "CSQLite", condition: .when(platforms: [.linux]))]),
    .testTarget(name: "LuqmaCoreTests", dependencies: ["LuqmaCore"]),
    .systemLibrary(name: "CSQLite", pkgConfig: "sqlite3", providers: [.apt(["libsqlite3-dev"])]),
]

let package = Package(
    name: "LuqmaCore",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [.library(name: "LuqmaCore", targets: ["LuqmaCore"])],
    targets: targets
)
