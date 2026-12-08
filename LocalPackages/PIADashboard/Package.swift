// swift-tools-version: 6.2

import PackageDescription

let package = Package(
    name: "PIADashboard",
    defaultLocalization: "en",
    platforms: [
        .iOS(.v15),
        .macCatalyst(.v15),
        .tvOS(.v17)
    ],
    products: [
        .library(
            name: "PIADashboard",
            targets: ["PIADashboard"],
        )
    ],
    dependencies: [
        .package(path: "../PIAAccessibility"),
        .package(path: "../PIAAssets"),
        .package(path: "../PIAFavorites"),
        .package(path: "../PIALibrary"),
        .package(path: "../PIALocalizations"),
        .package(path: "../PIAUI"),
        .package(url: "https://github.com/pia-foss/apple-core.git", exact: "0.2.0")
    ],
    targets: [
        .target(
            name: "PIADashboard",
            dependencies: [
                .product(name: "PIAAccessibility", package: "PIAAccessibility"),
                .product(name: "CoreArchitecture", package: "apple-core"),
                .product(name: "PIAAssetsMobile", package: "PIAAssets", condition: .when(platforms: [.iOS, .macCatalyst])),
                .product(name: "PIAAssetsFlags", package: "PIAAssets", condition: .when(platforms: [.iOS, .macCatalyst])),
                .product(name: "PIAFavorites", package: "PIAFavorites"),
                .product(name: "PIALibrary", package: "PIALibrary"),
                .product(name: "PIADesignSystem", package: "PIAUI"),
                .product(name: "PIASwiftUI", package: "PIAUI"),
                .product(name: "PIALocalizations", package: "PIALocalizations")
            ],
        ),
        .testTarget(
            name: "PIADashboardTests",
            dependencies: [
                "PIADashboard",
                .product(name: "CoreArchitecture", package: "apple-core"),
                .product(name: "PIAAccessibility", package: "PIAAccessibility"),
                .product(name: "PIAFavorites", package: "PIAFavorites"),
                .product(name: "PIALibrary", package: "PIALibrary")
            ]
        )
    ],
)
