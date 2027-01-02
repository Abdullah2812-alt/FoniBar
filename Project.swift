//
//  Project.swift
//  FocusBar
//
//  Created by Yanda on 26/12/26.
//

import ProjectDescription

let signing: SettingsDictionary = [
    "CODE_SIGN_STYLE": "Manual",
    "CODE_SIGN_IDENTITY": "2E408B5491DC831B783000BA1C473F15F6F515C4",
    "DEVELOPMENT_TEAM": "D3AB7Z9945",
]

let appGroup = "D3AB7Z9945.app.focusbar"

let project = Project(
    name: "FocusBar",
    options: .options(
        automaticSchemesOptions: .disabled,
        defaultKnownRegions: ["id", "en", "Base"],
        developmentRegion: "id"
    ),
    packages: [
        .remote(url: "https://github.com/batoulapps/adhan-swift", requirement: .upToNextMinor(from: "1.5.0")),
    ],
    settings: .settings(base: [
        "SWIFT_VERSION": "6.0",
        "SWIFT_DEFAULT_ACTOR_ISOLATION": "MainActor",
        "SWIFT_APPROACHABLE_CONCURRENCY": "YES",
        "MARKETING_VERSION": "0.2.0",
        "CURRENT_PROJECT_VERSION": "4",
        "SWIFT_EMIT_LOC_STRINGS": "YES",
        "LOCALIZATION_PREFERS_STRING_CATALOGS": "YES",
    ]),
    targets: [
        .target(
            name: "FocusBar",
            destinations: .macOS,
            product: .app,
            bundleId: "app.focusbar.FocusBar",
            deploymentTargets: .macOS("15.0"),
            infoPlist: .extendingDefault(with: [
                "CFBundleDisplayName": "Fonibar",
                "CFBundleShortVersionString": "$(MARKETING_VERSION)",
                "CFBundleVersion": "$(CURRENT_PROJECT_VERSION)",
                "LSApplicationCategoryType": "public.app-category.productivity",
                "LSUIElement": true,
                "NSMainStoryboardFile": "",
                "NSCalendarsFullAccessUsageDescription": "Fonibar menampilkan meeting berikutnya, mengingatkanmu sebelum mulai, dan menyesuaikan durasi sesi fokus agar tidak bentrok.",
                "NSAppleEventsUsageDescription": "Fonibar membaca alamat tab yang sedang aktif untuk memperingatkanmu saat membuka situs pengalih selama sesi fokus.",
            ]),
            sources: ["FocusBar/Sources/**", "FocusBar/Shared/**"],
            resources: ["FocusBar/Resources/**"],
            entitlements: .dictionary([
                "com.apple.security.application-groups": .array([.string(appGroup)]),
            ]),
            dependencies: [
                .target(name: "FocusBarWidget"),
                .package(product: "Adhan"),
            ],
            settings: .settings(base: signing.merging([
                "ASSETCATALOG_COMPILER_APPICON_NAME": "AppIcon",
                "PRODUCT_NAME": "Fonibar",
                "PRODUCT_MODULE_NAME": "FocusBar",
            ]) { _, new in new })
        ),
        .target(
            name: "FocusBarWidget",
            destinations: .macOS,
            product: .appExtension,
            bundleId: "app.focusbar.FocusBar.Widget",
            deploymentTargets: .macOS("15.0"),
            infoPlist: .extendingDefault(with: [
                "CFBundleDisplayName": "Fonibar",
                "CFBundleShortVersionString": "$(MARKETING_VERSION)",
                "CFBundleVersion": "$(CURRENT_PROJECT_VERSION)",
                "NSExtension": [
                    "NSExtensionPointIdentifier": "com.apple.widgetkit-extension",
                ],
            ]),
            sources: ["FocusBar/Widget/**", "FocusBar/Shared/**"],
            resources: ["FocusBar/WidgetResources/**"],
            entitlements: .dictionary([
                "com.apple.security.app-sandbox": true,
                "com.apple.security.application-groups": .array([.string(appGroup)]),
            ]),
            dependencies: [.sdk(name: "WidgetKit", type: .framework)],
            settings: .settings(base: signing.merging([
                "SWIFT_DEFAULT_ACTOR_ISOLATION": "nonisolated",
            ]) { _, new in new })
        ),
        .target(
            name: "FocusBarTests",
            destinations: .macOS,
            product: .unitTests,
            bundleId: "app.focusbar.FocusBarTests",
            deploymentTargets: .macOS("15.0"),
            infoPlist: .default,
            sources: ["FocusBar/Tests/**"],
            dependencies: [.target(name: "FocusBar")],
            settings: .settings(base: signing.merging([
                "TEST_HOST": "$(BUILT_PRODUCTS_DIR)/Fonibar.app/$(BUNDLE_EXECUTABLE_FOLDER_PATH)/Fonibar",
            ]) { _, new in new })
        ),
    ],
    schemes: [
        .scheme(
            name: "FocusBar",
            buildAction: .buildAction(targets: ["FocusBar"]),
            testAction: .targets(["FocusBarTests"], options: .options(language: "id", region: "ID")),
            runAction: .runAction(executable: "FocusBar")
        ),
    ]
)
