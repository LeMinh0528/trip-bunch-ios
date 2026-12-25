// swift-tools-version: 6.0
// Core, Domain, Data and Feature targets of the iOS app (ADR-014 §2, CODING_RULES §2.1). Layer rules are enforced by the
// dependency lists below: domains never see data/UI, features never see each other or data, and AppComposition (the
// composition root) is the only target that sees the Data modules. The app target links AppComposition and the features.
import PackageDescription

let designSystem: Target.Dependency = .product(name: "DesignSystem", package: "DesignSystem")
/// tr() / AppLanguage and EffectQueue without SwiftUI views: what a ViewModel imports instead of DesignSystem.
let presentation: Target.Dependency = .product(name: "Presentation", package: "DesignSystem")
/// What every feature may see besides its domains.
let feature: [Target.Dependency] = [designSystem, presentation, "CoreModelUI", "CoreModel"]
let grdb: Target.Dependency = .product(name: "GRDB", package: "GRDB.swift")

let package = Package(
    name: "Packages",
    defaultLocalization: "vi",
    platforms: [.iOS(.v16)],
    products: [
        .library(name: "AppComposition", targets: ["AppComposition"]),
        .library(name: "CoreModel", targets: ["CoreModel"]),
        .library(name: "CoreModelUI", targets: ["CoreModelUI"]),
        .library(name: "Fixtures", targets: ["Fixtures"]),
        .library(name: "Sync", targets: ["Sync"]),
        .library(name: "UserDomain", targets: ["UserDomain"]),
        .library(name: "TripDomain", targets: ["TripDomain"]),
        .library(name: "ItineraryDomain", targets: ["ItineraryDomain"]),
        .library(name: "ExpenseDomain", targets: ["ExpenseDomain"]),
        .library(name: "SettlementDomain", targets: ["SettlementDomain"]),
        .library(name: "HistoryDomain", targets: ["HistoryDomain"]),
        .library(name: "ChatDomain", targets: ["ChatDomain"]),
        .library(name: "PrepDomain", targets: ["PrepDomain"]),
        .library(name: "FeatureAuth", targets: ["FeatureAuth"]),
        .library(name: "FeatureTrips", targets: ["FeatureTrips"]),
        .library(name: "FeatureItinerary", targets: ["FeatureItinerary"]),
        .library(name: "FeatureExpense", targets: ["FeatureExpense"]),
        .library(name: "FeatureStats", targets: ["FeatureStats"]),
        .library(name: "FeatureMembers", targets: ["FeatureMembers"]),
        .library(name: "FeatureHistory", targets: ["FeatureHistory"]),
        .library(name: "FeatureSettings", targets: ["FeatureSettings"]),
        .library(name: "FeatureSync", targets: ["FeatureSync"]),
        .library(name: "FeatureChat", targets: ["FeatureChat"]),
        .library(name: "FeatureUpdate", targets: ["FeatureUpdate"]),
        .library(name: "FeaturePrep", targets: ["FeaturePrep"]),
    ],
    dependencies: [
        .package(path: "../DesignSystem"),
        // Sign in with Google (GoogleIdentityProvider in AppComposition only).
        .package(url: "https://github.com/google/GoogleSignIn-iOS", from: "8.0.0"),
        // API client generated from Sources/NetworkClient/openapi.yaml at build time (ADR-004, MOBILE §2).
        .package(url: "https://github.com/apple/swift-openapi-generator", from: "1.6.0"),
        .package(url: "https://github.com/apple/swift-openapi-runtime", from: "1.7.0"),
        .package(url: "https://github.com/apple/swift-openapi-urlsession", from: "1.0.0"),
        // Local mirror + outbox (LOCAL_DATA_MODEL §12, MOBILE §2).
        .package(url: "https://github.com/groue/GRDB.swift", from: "7.0.0"),
    ],
    targets: [
        // MARK: Core
        .target(name: "CoreModel"),
        .target(name: "Money", dependencies: ["CoreModel"]),
        /// Sample ids/names seeding the in-memory placeholders; only Data and DEBUG app code.
        .target(name: "Fixtures", dependencies: ["CoreModel"]),
        /// GRDB file + migrations (LOCAL_DATA_MODEL §12). Only Sync, Data modules and AppComposition.
        .target(name: "Database", dependencies: ["CoreModel", grdb]),
        /// Outbox sender + delta pull (MOBILE §2.1); features see only `SyncRepository` and the state types.
        .target(name: "Sync", dependencies: ["CoreModel", "Database", "NetworkClient", grdb]),
        /// Generated client + Keychain session + auth/426/error middlewares. Only Data modules and AppComposition.
        /// Not named `Network`: that is Apple's framework (NWPathMonitor in AppComposition).
        .target(
            name: "NetworkClient",
            dependencies: [
                "CoreModel",
                .product(name: "OpenAPIRuntime", package: "swift-openapi-runtime"),
                .product(name: "OpenAPIURLSession", package: "swift-openapi-urlsession"),
            ],
            plugins: [.plugin(name: "OpenAPIGenerator", package: "swift-openapi-generator")]
        ),
        /// Domain values → DesignSystem (money/date text, error copy, category/trip symbols and labels, sync badge state).
        .target(name: "CoreModelUI", dependencies: ["CoreModel", "Money", "TripDomain", designSystem]),

        // MARK: Domains (pure: CoreModel, Money, other domains only)
        .target(name: "UserDomain", dependencies: ["CoreModel"]),
        .target(name: "TripDomain", dependencies: ["CoreModel"]),
        .target(name: "ItineraryDomain", dependencies: ["CoreModel", "Money", "TripDomain"]),
        .target(name: "ExpenseDomain", dependencies: ["CoreModel", "Money", "TripDomain"]),
        .target(name: "SettlementDomain", dependencies: ["CoreModel", "Money", "TripDomain", "ExpenseDomain"]),
        .target(name: "HistoryDomain", dependencies: ["CoreModel", "TripDomain"]),
        .target(name: "ChatDomain", dependencies: ["CoreModel"]),
        .target(name: "PrepDomain", dependencies: ["CoreModel", "TripDomain"]),

        // MARK: Data (in-memory placeholders; never depend on another Data module)
        .target(name: "UserData", dependencies: ["UserDomain", "CoreModel", "NetworkClient"]),
        .target(name: "TripData", dependencies: ["TripDomain", "CoreModel", "NetworkClient", "Database", "Sync", grdb]),
        .target(name: "ItineraryData", dependencies: [
            "ItineraryDomain", "TripDomain", "CoreModel", "NetworkClient", "Database", "Sync", grdb,
        ]),
        .target(name: "ExpenseData", dependencies: [
            "ExpenseDomain", "TripDomain", "CoreModel", "Money", "NetworkClient", "Database", "Sync", grdb,
        ]),
        .target(name: "SettlementData", dependencies: ["SettlementDomain", "CoreModel", "NetworkClient", "Database", "Sync", grdb]),
        .target(name: "HistoryData", dependencies: [
            "HistoryDomain", "CoreModel", "NetworkClient", "Database", grdb,
            .product(name: "OpenAPIRuntime", package: "swift-openapi-runtime"),
        ]),
        .target(name: "ChatData", dependencies: ["ChatDomain", "CoreModel", "NetworkClient", "Database", "Sync", grdb]),
        .target(name: "PrepData", dependencies: ["PrepDomain", "CoreModel", "NetworkClient", "Database", "Sync", grdb]),

        // MARK: Features (SwiftUI; domains + DesignSystem + CoreModelUI only, never another feature or a Data module)
        .target(name: "FeatureAuth", dependencies: feature + ["UserDomain"], resources: [.process("Resources")]),
        .target(name: "FeatureTrips", dependencies: feature + ["TripDomain", "UserDomain", "SettlementDomain", "ChatDomain", "Sync"]),
        .target(name: "FeatureItinerary", dependencies: feature + ["Money", "TripDomain", "ItineraryDomain"]),
        .target(name: "FeatureExpense", dependencies: feature + [
            "Money", "TripDomain", "ItineraryDomain", "ExpenseDomain", "SettlementDomain",
        ]),
        .target(name: "FeatureStats", dependencies: feature + ["ExpenseDomain"]),
        .target(name: "FeatureMembers", dependencies: feature + ["TripDomain", "UserDomain"]),
        .target(name: "FeatureHistory", dependencies: feature + ["TripDomain", "HistoryDomain"]),
        .target(name: "FeatureSettings", dependencies: feature + ["UserDomain", "Sync"]),
        .target(name: "FeatureSync", dependencies: feature + ["Sync", "TripDomain"]),
        .target(name: "FeatureUpdate", dependencies: feature),
        .target(name: "FeatureChat", dependencies: feature + ["TripDomain", "ChatDomain"]),
        .target(name: "FeaturePrep", dependencies: feature + ["TripDomain", "PrepDomain"]),

        // MARK: Composition root (the only target that sees Data modules)
        .target(name: "AppComposition", dependencies: [
            "CoreModel", "Sync", "NetworkClient", "Database",
            "UserDomain", "TripDomain", "ItineraryDomain", "ExpenseDomain", "SettlementDomain", "HistoryDomain", "ChatDomain", "PrepDomain",
            "UserData", "TripData", "ItineraryData", "ExpenseData", "SettlementData", "HistoryData", "ChatData", "PrepData",
            .product(name: "GoogleSignIn", package: "GoogleSignIn-iOS"),
        ]),

        // MARK: Tests
        .testTarget(name: "MoneyTests", dependencies: ["Money", "CoreModel"]),
        .testTarget(name: "DomainTests", dependencies: ["CoreModel", "TripDomain", "ItineraryDomain", "ExpenseDomain"]),
        .testTarget(name: "SyncTests", dependencies: [
            "Sync", "TripData", "ItineraryData", "ItineraryDomain", "ExpenseData", "ExpenseDomain", "Database", "NetworkClient",
            "CoreModel", "TripDomain", "SettlementData", "SettlementDomain", "HistoryData", "HistoryDomain", grdb,
        ]),
    ],
    swiftLanguageModes: [.v6]
)
