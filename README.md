# TripBunch iOS

Native iOS app (Swift 6, SwiftUI, min iOS 16) — independent repo per [ADR-014](../../docs/decisions/ADR-014-independent-native-apps.md).
The spec repo (`docs/`, `api/openapi.yaml`, `testdata/vectors/`) is the source of truth.

## Build and run

```sh
open TripBunch.xcodeproj       # hand-maintained project (no generator); scheme TripBunch
xcodebuild -project TripBunch.xcodeproj -scheme TripBunch -destination 'generic/platform=iOS Simulator' build
xcodebuild -project TripBunch.xcodeproj -scheme TripBunch -destination 'platform=iOS Simulator,name=iPhone 16' test
cd Packages && xcodebuild test -scheme Packages-Package -destination 'platform=iOS Simulator,name=iPhone 16'
python3 scripts/gen_strings.py # after localization.json or scripts/strings-gaps/*.json change
```

The package tests run `Packages/Tests/MoneyTests` against `testdata/vectors/`, copied from the spec repo (see
`testdata/SOURCE.md`). A new app-target file goes into `TripBunch.xcodeproj` by hand (Xcode › Add Files); module code
goes into `Packages/Sources/<Module>/` and needs no project change.

## Layout

```text
TripBunch.xcodeproj       targets TripBunch, TripBunchTests, TripBunchUITests; local packages Packages + DesignSystem
TripBunch/
  App/                    @main, TabView (Home · Thống kê · Cài đặt), one NavigationStack per tab, routes,
                          feature dependency structs + cross-feature navigation closures; Platform/ glue (BG sync, crash)
  Configuration/          Shared/Debug/Release.xcconfig: bundle id, versions, iOS 16, Swift 6 strict, Info.plist keys
  Resources/              Assets.xcassets, Info.plist (localizations only), InfoPlist.xcstrings
  TripBunch.entitlements
TripBunchTests/           app-target smoke test         TripBunchUITests/   launch test
DesignSystem/             standalone package, no dependencies: tokens, components (formatted text, SF Symbol names,
                          colours in), String Catalog, tr()
Packages/Package.swift    package "Packages", one target per module; layer rules = target dependencies
  Sources/CoreModel/      ids (UUID v7), Money, DecimalNumber, LocalDate, enums, AppError, Broadcast, combineLatest
  Sources/Money/          split / convert / balance / settle — exact integer arithmetic
  Sources/CoreModelUI/    domain values → DesignSystem: MoneyFormat, DateText, ErrorText, category/trip symbols and
                          labels, currency/category pickers, MoneyText(Money)/ExpenseRow(category:)/SyncBadge(SyncStatus)…
  Sources/Sync/           public SyncRepository + use cases; PlaceholderOutbox (in-memory)
  Sources/<D>Domain/      models, repository protocols, <Verb><Noun>UseCase   (User, Trip, Itinerary, Expense, Settlement, History)
  Sources/<D>Data/        internal in-memory actor + one public builder
  Sources/Feature<F>/     SwiftUI screens (route enum + view builder public, everything else internal)
  Sources/AppComposition/ composition root: AppContainer (data builders → repositories), NetworkConnectivity, identity
  Tests/MoneyTests/       shared money vectors
scripts/gen_strings.py    localization.json (+ strings-gaps/*.json) → DesignSystem Localizable.xcstrings
testdata/vectors/         copy of the shared money vectors
```

Dependency direction: Feature → Domain (+ DesignSystem, CoreModelUI, CoreModel, Sync's public protocol) ; Data → Domain + Sync ;
Domain → CoreModel, Money, other domains (`itinerary/expense → trip`, `settlement → expense`) ; CoreModelUI → CoreModel,
Money, DesignSystem ; DesignSystem → nothing. Features never import each other or any Data module; AppComposition is the
only module that sees Data modules, and the app target connects the features with closures.

## Placeholders to replace

- `ponytail:` **no `Database` (GRDB) and `Network` (swift-openapi-generator) packages yet.** Every `<D>Data` module is an
  in-memory actor seeded from `PlaceholderSeed` with simulated latency. Each method carries
  `// TODO(api): <operationId>` — swap for the generated client + GRDB transaction (+ outbox row for offline entities).
- `Sync/PlaceholderOutbox` fakes the sync engine (sends after 2.5 s unless the trip is paused). Replace with the
  GRDB `pending_mutations` outbox, sender, delta pull and WebSocket (MOBILE §2.1).
- `// TODO(setup):` Google Sign-In SDK (`Packages/Sources/AppComposition/PlaceholderIdentityProvider.swift`), AVFoundation/Vision QR
  scanning (FeatureMembers), BGTaskScheduler and Crashlytics (`TripBunch/App/Platform/BackgroundSync.swift`), the official
  Google "G" asset, App Store id for SCR-030, Be Vietnam Pro font files (the type scale falls back to SF Pro).
- Strings: `scripts/strings-gaps/*.json` holds texts that are `TBD` or missing in `localization.json`
  (design-system gaps) — push them upstream, then delete the gap entries.
