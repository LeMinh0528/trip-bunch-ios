// swift-tools-version: 6.0
// Design-system adapter (tokens, components, String Catalog, tr()); see docs/design-system. Standalone: no dependencies,
// takes formatted text, SF Symbol names and colours only. Domain values are mapped by CoreModelUI in Packages.
import PackageDescription

let package = Package(
    name: "DesignSystem",
    defaultLocalization: "vi",
    platforms: [.iOS(.v16)],
    products: [.library(name: "DesignSystem", targets: ["DesignSystem"])],
    targets: [.target(name: "DesignSystem", resources: [.process("Resources")])],
    swiftLanguageModes: [.v6]
)
