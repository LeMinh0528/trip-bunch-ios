// swift-tools-version: 6.0
// Design-system adapter (tokens, components, tr()); see docs/design-system. Standalone: no dependencies outside this
// package, takes formatted text, SF Symbol names and colours only. Domain values are mapped by CoreModelUI in Packages.
// `Presentation` is the non-UI part ViewModels may import: String Catalog + tr() / AppLanguage, EffectQueue.
// DesignSystem re-exports it, so views keep a single import.
import PackageDescription

let package = Package(
    name: "DesignSystem",
    defaultLocalization: "vi",
    platforms: [.iOS(.v16)],
    products: [
        .library(name: "DesignSystem", targets: ["DesignSystem"]),
        .library(name: "Presentation", targets: ["Presentation"]),
    ],
    targets: [
        .target(name: "Presentation", resources: [.process("Resources")]),
        .target(name: "DesignSystem", dependencies: ["Presentation"], resources: [.process("Resources")]),
    ],
    swiftLanguageModes: [.v6]
)
