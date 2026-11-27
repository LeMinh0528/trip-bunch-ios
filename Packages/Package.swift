// swift-tools-version: 6.0
// Core, Domain, Data and Feature targets of the iOS app (ADR-014 §2, CODING_RULES §2.1). Layer rules are enforced by the
// dependency lists below: domains never see data/UI, features never see each other or data, and AppComposition (the
// composition root) is the only target that sees the Data modules. The app target links AppComposition and the features.
import PackageDescription

let designSystem: Target.Dependency = .product(name: "DesignSystem", package: "DesignSystem")
/// What every feature may see besides its domains.
let feature: [Target.Dependency] = [designSystem, "CoreModelUI", "CoreModel"]

let package = Package(
    name: "Packages",
    defaultLocalization: "vi",
    platforms: [.iOS(.v16)],
    products: [
        .library(name: "AppComposition", targets: ["AppComposition"]),
        .library(name: "CoreModel", targets: ["CoreModel"]),
        .library(name: "CoreModelUI", targets: ["CoreModelUI"]),
        .library(name: "Sync", targets: ["Sync"]),
        .library(name: "UserDomain", targets: ["UserDomain"]),
        .library(name: "TripDomain", targets: ["TripDomain"]),
        .library(name: "ItineraryDomain", targets: ["ItineraryDomain"]),
        .library(name: "ExpenseDomain", targets: ["ExpenseDomain"]),
        .library(name: "SettlementDomain", targets: ["SettlementDomain"]),
        .library(name: "HistoryDomain", targets: ["HistoryDomain"]),
        .library(name: "FeatureAuth", targets: ["FeatureAuth"]),
        .library(name: "FeatureTrips", targets: ["FeatureTrips"]),
        .library(name: "FeatureItinerary", targets: ["FeatureItinerary"]),
        .library(name: "FeatureExpense", targets: ["FeatureExpense"]),
        .library(name: "FeatureStats", targets: ["FeatureStats"]),
        .library(name: "FeatureMembers", targets: ["FeatureMembers"]),
        .library(name: "FeatureHistory", targets: ["FeatureHistory"]),
        .library(name: "FeatureSettings", targets: ["FeatureSettings"]),
        .library(name: "FeatureSync", targets: ["FeatureSync"]),
        .library(name: "FeatureUpdate", targets: ["FeatureUpdate"]),
    ],
    dependencies: [
        .package(path: "../DesignSystem"),
    ],
    targets: [
        // MARK: Core
        .target(name: "CoreModel"),
        .target(name: "Money", dependencies: ["CoreModel"]),
        .target(name: "Sync", dependencies: ["CoreModel"]),
        /// Domain values → DesignSystem (money/date text, error copy, category/trip symbols and labels, sync badge state).
        .target(name: "CoreModelUI", dependencies: ["CoreModel", "Money", designSystem]),

        // MARK: Domains (pure: CoreModel, Money, other domains only)
        .target(name: "UserDomain", dependencies: ["CoreModel"]),
        .target(name: "TripDomain", dependencies: ["CoreModel"]),
        .target(name: "ItineraryDomain", dependencies: ["CoreModel", "Money", "TripDomain"]),
        .target(name: "ExpenseDomain", dependencies: ["CoreModel", "Money", "TripDomain"]),
        .target(name: "SettlementDomain", dependencies: ["CoreModel", "Money", "TripDomain", "ExpenseDomain"]),
        .target(name: "HistoryDomain", dependencies: ["CoreModel", "TripDomain"]),

        // MARK: Data (in-memory placeholders; never depend on another Data module)
        .target(name: "UserData", dependencies: ["UserDomain", "CoreModel"]),
        .target(name: "TripData", dependencies: ["TripDomain", "CoreModel", "Sync"]),
        .target(name: "ItineraryData", dependencies: ["ItineraryDomain", "TripDomain", "CoreModel", "Sync"]),
        .target(name: "ExpenseData", dependencies: ["ExpenseDomain", "TripDomain", "CoreModel", "Money", "Sync"]),
        .target(name: "SettlementData", dependencies: ["SettlementDomain", "CoreModel"]),
        .target(name: "HistoryData", dependencies: ["HistoryDomain", "CoreModel"]),

        // MARK: Features (SwiftUI; domains + DesignSystem + CoreModelUI only, never another feature or a Data module)
        .target(name: "FeatureAuth", dependencies: feature + ["UserDomain"], resources: [.process("Resources")]),
        .target(name: "FeatureTrips", dependencies: feature + ["TripDomain", "UserDomain", "Sync"]),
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

        // MARK: Composition root (the only target that sees Data modules)
        .target(name: "AppComposition", dependencies: [
            "CoreModel", "Sync",
            "UserDomain", "TripDomain", "ItineraryDomain", "ExpenseDomain", "SettlementDomain", "HistoryDomain",
            "UserData", "TripData", "ItineraryData", "ExpenseData", "SettlementData", "HistoryData",
        ]),

        // MARK: Tests
        .testTarget(name: "MoneyTests", dependencies: ["Money", "CoreModel"]),
    ],
    swiftLanguageModes: [.v6]
)
