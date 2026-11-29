// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "Switcher",
    platforms: [.macOS(.v13)],
    products: [
        .executable(name: "Switcher", targets: ["Switcher"]),
    ],
    targets: [
        // Чистая логика распознавания: без AppKit, без сети, покрыта тестами.
        .target(
            name: "SwitcherCore",
            exclude: ["Resources"]
        ),
        // Приложение в строке меню: перехват клавиатуры, раскладки, меню.
        .executableTarget(
            name: "Switcher",
            dependencies: ["SwitcherCore"]
        ),
        .testTarget(
            name: "SwitcherCoreTests",
            dependencies: ["SwitcherCore"]
        ),
    ]
)
