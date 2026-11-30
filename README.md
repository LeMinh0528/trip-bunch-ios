# TripBunch iOS

Native iOS app (Swift 6, SwiftUI, min iOS 16) — independent repo per [ADR-014](../../docs/decisions/ADR-014-independent-native-apps.md).
The spec repo (`docs/`, `api/openapi.yaml`, `testdata/vectors/`) is the source of truth.

## Build and run

```sh
open TripBunch.xcodeproj       # hand-maintained project (no generator); schemes TripBunch (prod) / TripBunch Alpha
xcodebuild -project TripBunch.xcodeproj -scheme TripBunch -destination 'generic/platform=iOS Simulator' build
xcodebuild -project TripBunch.xcodeproj -scheme 'TripBunch Alpha' -destination 'generic/platform=iOS Simulator' build
xcodebuild -project TripBunch.xcodeproj -scheme TripBunch -destination 'platform=iOS Simulator,name=iPhone 16' test
cd Packages && xcodebuild test -scheme Packages-Package -destination 'platform=iOS Simulator,name=iPhone 16'
python3 scripts/gen_strings.py # after localization.json or scripts/strings-gaps/*.json change
python3 scripts/gen_tokens.py  # after tokens.json / trip-icons.json changes (→ Foundation/ColorTokens.swift + Tokens.swift)
python3 scripts/gen_catalog.py # after adding/renaming a named #Preview (→ every module's DebugCatalog.swift + the list in
                               # TripBunch/App/AppModel+Debug.swift); `--check` exits 1 when a catalog is stale
```

The package tests run `Packages/Tests/MoneyTests` against `testdata/vectors/`, copied from the spec repo (see
`testdata/SOURCE.md`), and `Packages/Tests/DomainTests` (budget / spending calculators, permissions). A new app-target file goes into `TripBunch.xcodeproj` by hand (Xcode › Add Files); module code
goes into `Packages/Sources/<Module>/` and needs no project change.

## Environments

Two runtime environments, one build configuration pair each. Tests run on the `TripBunch` scheme only.

| Scheme | Run | Archive | Bundle id | Name | API | Web (invite links, Universal Links) |
| --- | --- | --- | --- | --- | --- | --- |
| `TripBunch` (prod, real users) | `Debug` | `Release` | `com.capybanana.tripbunch` | TripBunch | `https://api.tripbunchapp.com/v1` | `https://tripbunchapp.com` |
| `TripBunch Alpha` | `Debug-Alpha` | `Release-Alpha` | `com.capybanana.tripbunch.alpha` | TripBunch α | `https://alpha-api.tripbunchapp.com/v1` | `https://alpha.tripbunchapp.com` |

- `TripBunch/Configuration/`: `Shared` → `Debug` / `Release` (compiler flags) ; env values in `Prod.xcconfig` /
  `Alpha.xcconfig` ; each build configuration's file composes them (`Debug-Alpha.xcconfig` = `Debug` + `Alpha` +
  optional `Local`). Test targets use plain `Debug` / `Release`. Local packages follow the configuration name
  (`Debug*` → debug, `Release*` → release).
- The values reach Swift as Info.plist keys `TBEnvironment`, `TBApiBaseURL`, `TBWebBaseURL` (`Resources/Info.plist`),
  read once by `AppEnvironment.fromInfoPlist()` (AppComposition) in `TripBunchApp` and injected from `AppContainer`.
  A missing or malformed key crashes at launch in every configuration — never a fallback to another environment.
  Features and domains never read Bundle/Info.plist.
- `TripBunch.entitlements` uses `applinks:$(WEB_HOST)`, so each environment claims only its own domain.

**Local backend** (Debug and Debug-Alpha only): `cp TripBunch/Configuration/Local.xcconfig.example
TripBunch/Configuration/Local.xcconfig` (git-ignored) and adjust `API_BASE_URL` — write `http:/$()/localhost:8080/v1`,
since `//` starts an xcconfig comment. Plain http works only for local hosts (`NSAllowsLocalNetworking` in Info.plist); on a physical device use an https
tunnel. Keep Info.plist plain XML (no `#ifdef`) — Xcode rewrites an unparsable plist as an empty dict.
Release configurations never read `Local.xcconfig`.

## Layout

```text
TripBunch.xcodeproj       targets TripBunch, TripBunchTests, TripBunchUITests; local packages Packages + DesignSystem
TripBunch/
  App/                    @main, TabView (Home · Thống kê · Cài đặt), one NavigationStack per tab, routes;
                          AppNavigator (one switch line per feature) + AppNavigator+<Feature>.swift (that feature's
                          dependency struct from the container, its navigation closures, its view); AppModel+Debug
                          (DEBUG launch arguments); Platform/ glue (BG sync, crash)
  Configuration/          Shared/Debug/Release.xcconfig: versions, iOS 16, Swift 6 strict, Info.plist keys ;
                          Prod/Alpha.xcconfig: bundle id, name, URLs ; (Debug|Release)-(Prod|Alpha).xcconfig compose them ;
                          Local.xcconfig.example
  Resources/              Assets.xcassets, Info.plist (localizations, TB* environment keys, NSAllowsLocalNetworking), InfoPlist.xcstrings
  TripBunch.entitlements
TripBunchTests/           app-target smoke test         TripBunchUITests/   launch test
DesignSystem/             standalone package, no outside dependencies. Target Presentation (no views): String Catalog,
                          tr() with ICU plural/select, AppLanguage, EffectQueue — what ViewModels import; target
                          DesignSystem (re-exports Presentation): M3 tokens (colour roles + motion/shape/elevation/component/adaptation
                          generated from tokens.json 0.5.0, trip icons from trip-icons.json), illustrations (SVG, asset catalog),
                          Be Vietnam Pro (Resources/Fonts, OFL), components one file per family (formatted text,
                          SF Symbol names, colours in; no business rules)
Packages/Package.swift    package "Packages", one target per module; layer rules = target dependencies
  Sources/CoreModel/      ids (UUID v7), Money, DecimalNumber, LocalDate, enums, AppError, Broadcast, combineLatest
  Sources/Fixtures/       PlaceholderSeed: sample ids for the DEBUG deep links only
  Sources/Money/          split / convert / balance / settle — exact integer arithmetic
  Sources/CoreModelUI/    domain values → DesignSystem: MoneyFormat, DateText, ErrorText, category/trip symbols and
                          labels, currency/category pickers, MemberPickerList (list part of every member picker),
                          MoneyText(Money)/ExpenseRow(category:)/SyncBadge(SyncStatus)…
  Sources/Database/       AppDatabase: GRDB file, migrations (LOCAL_DATA_MODEL §12), observe(), owner reset
  Sources/Sync/           public SyncRepository + use cases; SyncEngine (outbox sender, delta pull), SyncHandler,
                          PendingMutation
  Sources/<D>Domain/      models, repository protocols, <Verb><Noun>UseCase   (User, Trip, Itinerary, Expense, Settlement, History)
  Sources/NetworkClient/  openapi.yaml copy + generator config, APIClient (middlewares), SessionStore (Keychain)
  Sources/<D>Data/        GRDB rows + API calls behind the domain protocols, one package builder each
  Sources/Feature<F>/     SwiftUI screens (route enum, <F>Dependencies, <F>Navigation, view builder public; rest internal)
  Sources/AppComposition/ composition root: AppEnvironment (Info.plist → URLs), AppContainer (data builders →
                          repositories), AppContainer+UseCases (every use case, built only here), NetworkConnectivity,
                          identity, build/device info
  Tests/MoneyTests/       shared money vectors          Tests/DomainTests/  domain calculators and permissions
scripts/gen_strings.py    localization.json (+ strings-gaps/*.json) → DesignSystem Localizable.xcstrings (drops deprecated keys)
scripts/gen_catalog.py    named #Preview("…") blocks → <Module>/DebugCatalog.swift (key <File>.<Preview>, File = file
                          name minus "View"), opened with `-debugScreen preview:<key>` in DEBUG; unnamed #Preview stays
                          Xcode-only. A new module gets an empty DebugCatalog.swift once, then the script fills it
scripts/gen_tokens.py     tokens.json → Foundation/ColorTokens.swift (roles, hues, trip tints, light + dark) and Tokens.swift
                          (motion, shape, elevation, component.*, adaptation, trip icon sizes + SF Symbols)
testdata/vectors/         copy of the shared money vectors
```

Dependency direction: Feature → Domain (+ DesignSystem, Presentation, CoreModelUI, CoreModel, Sync's public protocol) ;
Data → Domain + Sync + Fixtures ; Domain → CoreModel, Money, other domains (`itinerary/expense → trip`,
`settlement → expense`) ; CoreModelUI → CoreModel, Money, TripDomain, DesignSystem ; DesignSystem → Presentation → nothing. Features never import each other or any Data module; AppComposition is the
only module that sees Data modules, and the app target connects the features with closures.

## Screen conventions

- Files of a screen: `XxxView` (owns the `@StateObject` ViewModel, maps effects to navigation) → stateless
  `XxxScreen(state:onIntent:)` → sections → `#Preview`s; `XxxContract.swift` = `XxxUiState` / `XxxIntent` / `XxxUiEffect`
  (no effect enum when there is no one-time event); `Components/` = sub-views and `*PreviewData.swift`.
- ViewModels take exactly the use cases, repository protocols and values they use (never a `*Dependencies` bag);
  `<F>Dependencies` only exists at the route level to build them. Use cases are built in `AppContainer+UseCases` only.
- Reads: a ViewModel may observe a repository directly when each stream fills its own state field. Writes, business
  rules and anything combining several repositories go through a domain use case (`ObserveTripMembersUseCase`,
  `ObserveTripExpensesUseCase`, …).
- Business rules (permissions, money totals / averages / percentages) are domain functions. Display mapping (filter,
  group, sort, titles) is done by the ViewModel or as a derived property of the UiState (Contract file). Views and
  components only render: no sums, grouping, filtering or permission checks.
- `@State` only for UI-only ephemeral state the ViewModel never reads (sheet open, picker editing, snackbar).
- Observation loops are `async` ViewModel methods run by the view's `.task {}`; a cancellable load is a stored `Task`
  cancelled when replaced; one-shot writes may be fire-and-forget `Task {}`. `CancellationError` is never turned into
  an error state.
- ViewModels import `Presentation`, never SwiftUI / UIKit / DesignSystem; platform values (device info, camera) are
  injected.
- Device locale values (first weekday) are never read in a ViewModel init: the view sends `.localeChanged(…)` from
  its `.task` (and on change).

## Adding a feature

`Packages/Package.swift` (target + product) → link the product in the app target → `AppRoute` case + one line in
`AppNavigator.view` (skip both for a tab root or gate) → `TripBunch/App/AppNavigator+<Feature>.swift` → an empty
`DebugCatalog.swift` in the module, then `python3 scripts/gen_catalog.py` (adds it to the DEBUG catalog list; add the
module's `import` in `AppModel+Debug.swift`).

## Placeholders to replace

- `NetworkClient` (not `Network`: Apple's framework) generates the client from `Sources/NetworkClient/openapi.yaml`
  (a copy of the spec repo's `api/openapi.yaml`, re-copy, never edit) with swift-openapi-generator at build time.
  First build in Xcode asks to **Trust & Enable** the OpenAPIGenerator plugin; on the command line pass
  `-skipPackagePluginValidation`. `APIClient` adds `X-App-Platform`/`X-App-Version`, the bearer token, one shared
  refresh on 401, 426 → SCR-030, and maps the error envelope to `AppError`; tokens + last user are in the Keychain.
  `UserData` is real for guest / Google sign-in, upgrade, logout and `GET /me`. `TripData` reads trips, members and
  fx rates from GRDB (works offline) and fills it from the API and delta pull (`TripSyncHandler`); the favourite is
  written offline through the outbox, every other trip / member write is online only (2xx written to GRDB). Join
  requests stay in memory. The DB is wiped when another account (or nobody) signs in.
- `SyncEngine` sends `pending_mutations` per trip (rejected head blocks the trip, backoff 1s → 5 min, 409 → latest wins)
  and delta-pulls `GET /trips/{id}/changes` (snapshot without cursor / after 410) on sign-in, foreground, network back,
  the BGTaskScheduler task and when a trip opens. An outbox 409 publishes `SyncEngine.takenLatest`; the expense tab /
  detail show `sync_taken_latest`. Tests: `Packages/Tests/SyncTests` (`xcodebuild test -scheme Packages-Package -only-testing:SyncTests`).
- `ExpenseData` is real: GRDB `expenses` / `expense_payers` / `expense_splits` (migration `v3_expenses`), offline
  create / edit / delete through the outbox (`ExpenseCreate` body; updates send changed fields, payers + splits +
  split_method together), `ExpenseSyncHandler`; stats, revisions, report, `/me/stats`, reference rates are online
  reads. `Trip.hasExpenses` comes from the local `expenses` table.
- `SettlementData` is real: GRDB `settlements` (migration `v4_settlements_history`), `SettlementSyncHandler`; balances
  are computed on the device from local expenses + settlements; "Đã chuyển" / undo are online only (2xx into GRDB,
  then a pull — the last payment settles the trip). End / reopen / merge placeholder pull the trip afterwards.
- `HistoryData` is real: `listHistory` online, the first unfiltered page cached in `history_page` for offline.
  `ponytail:` server `data` fields per type are not pinned in the docs; values pass through as text (amounts
  unformatted), `<x>_member_id` gives `<x>` = member name (`HistoryText`).
- Still `TODO(api)`: profile edit, delete account, data export (`UserData`, backend returns 501). `Fixtures` remains
  only for the DEBUG deep links in `AppModel+Debug.swift`.
- `// TODO(setup):` prod Google OAuth client (`GOOGLE_IOS_CLIENT_ID` empty in `Prod.xcconfig`), AVFoundation/Vision QR
  scanning (FeatureMembers), Crashlytics (`TripBunch/App/Platform/BackgroundSync.swift`), the official
  Google "G" asset, App Store id for SCR-030.
- `// TODO(setup):` Firebase — one `GoogleService-Info.plist` per environment (git-ignored), picked by build
  configuration (note in `Prod.xcconfig`). Apple Developer: App ID `com.capybanana.tripbunch.alpha` with Associated
  Domains, and `apple-app-site-association` served on both `tripbunchapp.com` and `alpha.tripbunchapp.com`.
- Strings: `scripts/strings-gaps/*.json` holds texts that are `TBD` or missing in `localization.json`
  (design-system gaps) — push them upstream, then delete the gap entries.
