// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "swift-modbus",
    platforms: [.macOS(.v14)],
    products: [
        .library(name: "Modbus", targets: ["Modbus"]),
        .executable(name: "modbus-demo", targets: ["modbus-demo"]),
    ],
    targets: [
        // libmodbus is fetched/built by Conan (see conanfile.txt); SwiftPM finds it via pkg-config.
        .systemLibrary(name: "CLibmodbus", pkgConfig: "libmodbus"),
        .target(name: "Modbus", dependencies: ["CLibmodbus"]),
        .executableTarget(name: "modbus-demo", dependencies: ["Modbus"]),
        .testTarget(name: "ModbusTests", dependencies: ["Modbus"]),
    ]
)
