// swift-tools-version: 6.2

import PackageDescription

let package = Package(
    name: "ToDoDoMCP",
    platforms: [.macOS(.v26)],
    products: [.executable(name: "tododo-mcp", targets: ["ToDoDoMCP"])],
    dependencies: [
        .package(url: "https://github.com/modelcontextprotocol/swift-sdk.git", exact: "0.12.1"),
    ],
    targets: [
        .executableTarget(name: "ToDoDoMCP", dependencies: [
            .product(name: "MCP", package: "swift-sdk"),
        ]),
    ]
)
