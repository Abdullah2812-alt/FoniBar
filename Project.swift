//
//  Project.swift
//  FocusBar
//
//  Created by Yanda on 26/12/26.
//

import ProjectDescription

/// Apple Development (berlaku s.d. 11 Mei 2027). Dipilih lewat hash SHA-1 karena
/// di keychain ada beberapa sertifikat lama (dicabut) dengan nama yang sama.
/// Signature yang tetap membuat izin Kalender/Automation tidak diminta ulang tiap build.
/// Harus dipasang di level target: Tuist memberi default "-" (ad-hoc) di sana,
/// dan level target selalu mengalahkan level project.
let signing: SettingsDictionary = [
    "CODE_SIGN_STYLE": "Manual",
    "CODE_SIGN_IDENTITY": "2E408B5491DC831B783000BA1C473F15F6F515C4",
    "DEVELOPMENT_TEAM": "D3AB7Z9945",
]

/// Container bersama app dan widget. Di macOS, App Group berawalan Team ID
/// tidak butuh provisioning profile.
let appGroup = "D3AB7Z9945.app.focusbar"

let project = Project(
    name: "FocusBar",
    // Teks di kode ditulis dalam bahasa Indonesia; terjemahan Inggris ada di String Catalog.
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
        // Sama seperti template Xcode terbaru: semua kode default di MainActor.
        "SWIFT_DEFAULT_ACTOR_ISOLATION": "MainActor",
        "SWIFT_APPROACHABLE_CONCURRENCY": "YES",
        "MARKETING_VERSION": "0.1.2",
        "CURRENT_PROJECT_VERSION": "3",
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
                // Tuist mengisi versi dengan nilai tetap "1.0"; arahkan ke build setting.
                "CFBundleShortVersionString": "$(MARKETING_VERSION)",
                "CFBundleVersion": "$(CURRENT_PROJECT_VERSION)",
                "LSApplicationCategoryType": "public.app-category.productivity",
                // Tanpa ikon di Dock: app hanya hidup di menu bar.
                "LSUIElement": true,
                "NSMainStoryboardFile": "",
                // Teks yang tampil di dialog izin Kalender dan Automation.
                "NSCalendarsFullAccessUsageDescription": "Fonibar menampilkan meeting berikutnya, mengingatkanmu sebelum mulai, dan menyesuaikan durasi sesi fokus agar tidak bentrok.",
                "NSAppleEventsUsageDescription": "Fonibar membaca alamat tab yang sedang aktif untuk memperingatkanmu saat membuka situs pengalih selama sesi fokus.",
            ]),
            sources: ["FocusBar/Sources/**", "FocusBar/Shared/**"],
            resources: ["FocusBar/Resources/**"],
            // App utama tidak di-sandbox; cukup App Group untuk berbagi data dengan widget.
            entitlements: .dictionary([
                "com.apple.security.application-groups": .array([.string(appGroup)]),
            ]),
            dependencies: [
                .target(name: "FocusBarWidget"),
                // Perhitungan waktu shalat (MIT, Batoul Apps).
                .package(product: "Adhan"),
            ],
            settings: .settings(base: signing.merging([
                "ASSETCATALOG_COMPILER_APPICON_NAME": "AppIcon",
                // Nama yang dilihat pengguna: Fonibar.app. Nama modul, bundle ID, App Group, dan folder
                // data tetap "FocusBar" supaya pengaturan, data, dan izin yang sudah ada tidak hilang.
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
            // Widget extension wajib di-sandbox.
            entitlements: .dictionary([
                "com.apple.security.app-sandbox": true,
                "com.apple.security.application-groups": .array([.string(appGroup)]),
            ]),
            dependencies: [.sdk(name: "WidgetKit", type: .framework)],
            settings: .settings(base: signing.merging([
                // Protokol WidgetKit tidak terikat MainActor; default isolasi app tidak cocok di sini.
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
                // Tuist menebak nama file program dari nama target; app-nya sekarang Fonibar.app.
                "TEST_HOST": "$(BUILT_PRODUCTS_DIR)/Fonibar.app/$(BUNDLE_EXECUTABLE_FOLDER_PATH)/Fonibar",
            ]) { _, new in new })
        ),
    ],
    schemes: [
        // Tes membandingkan teks Indonesia, jadi dijalankan dalam bahasa sumber apa pun bahasa Mac-nya.
        .scheme(
            name: "FocusBar",
            buildAction: .buildAction(targets: ["FocusBar"]),
            testAction: .targets(["FocusBarTests"], options: .options(language: "id", region: "ID")),
            runAction: .runAction(executable: "FocusBar")
        ),
    ]
)
