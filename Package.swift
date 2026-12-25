// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Yordamchi",
    platforms: [.macOS(.v14)],
    products: [.executable(name: "Yordamchi", targets: ["Yordamchi"])],
    targets: [.executableTarget(name: "Yordamchi")]
)
