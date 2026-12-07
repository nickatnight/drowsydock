// swift-tools-version: 6.0

import PackageDescription

let package = Package(
  name: "DrowsyDockKit",
  platforms: [.macOS(.v14)],
  products: [
    .library(name: "DrowsyDock", targets: ["DrowsyDock"])
  ],
  dependencies: [],
  targets: [
    .target(name: "DockOverlayKit"),
    .target(name: "DrowsyDockCore"),
    .target(name: "DrowsyDock", dependencies: ["DockOverlayKit", "DrowsyDockCore"]),
    .target(name: "DockOverlayKitTestSupport", dependencies: ["DockOverlayKit"]),
    .testTarget(
      name: "DockOverlayKitTests",
      dependencies: ["DockOverlayKit", "DockOverlayKitTestSupport"]
    ),
    .testTarget(name: "DrowsyDockCoreTests", dependencies: ["DrowsyDockCore"]),
    .testTarget(
      name: "DrowsyDockTests",
      dependencies: [
        "DockOverlayKit", "DockOverlayKitTestSupport", "DrowsyDock", "DrowsyDockCore",
      ],
      exclude: ["Snapshots"]
    ),
  ]
)
