import SwiftUI

/// Where a segmented control sits. design-01: the track looks the same everywhere (surface-container-high); `band`
/// keeps the larger 56pt root-header size.
public enum SegmentPlacement: Sendable {
    case tray, band, card
}

/// TripBunch segmented control (not the M3 outlined one): a surface-container-high pill track with a sliding white
/// thumb (primary 700 label, `segmentedThumb` lift); unselected labels on-surface-variant.
/// 44pt (36pt `isSmall`), 4pt (3pt) padding, 2pt between segments; colour change 300ms standard easing.
/// Accessibility text sizes (200 %): labels wrap to 2 lines and the track grows, never cut (11-adapt).
public struct SegmentedControl: View {
    private let options: [String]
    private let placement: SegmentPlacement
    private let isSmall: Bool
    @Binding private var selection: Int
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize
    @Namespace private var thumb

    public init(options: [String], selection: Binding<Int>, placement: SegmentPlacement = .tray, isSmall: Bool = false) {
        self.options = options
        _selection = selection
        self.placement = placement
        self.isSmall = isSmall
    }

    public var body: some View {
        HStack(spacing: 2) {
            ForEach(options.indices, id: \.self) { index in
                let isOn = index == selection
                Button {
                    withAnimation(Motion.standard(reduceMotion: reduceMotion)) { selection = index }
                } label: {
                    let wraps = typeSize.isAccessibilitySize
                    label(options[index], isOn: isOn)
                        .foregroundStyle(isOn ? AppColor.primary : AppColor.onSurfaceVariant)
                        .lineLimit(wraps ? 2 : 1)
                        .minimumScaleFactor(wraps ? 1 : 0.8)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, Spacing.sm)
                        .padding(.vertical, wraps ? 6 : 0)
                        // Every segment as tall as the tallest one (the track's ideal height, see fixedSize below).
                        .frame(maxWidth: .infinity, minHeight: trackHeight - trackPadding * 2, maxHeight: .infinity)
                        .background { if isOn { SegmentThumb(namespace: thumb) } }
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isOn ? [.isSelected, .isButton] : .isButton)
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .padding(trackPadding)
        .segmentTrack()
    }

    /// Band = root header (`color.rootHeader`): 56pt track, 5pt padding, 16/20 semibold labels.
    private var isBand: Bool { placement == .band && !isSmall }
    private var trackPadding: CGFloat { isSmall ? 3 : isBand ? Tokens.Component.Segmented.bandInset : Spacing.xs }
    private var trackHeight: CGFloat {
        isSmall ? ComponentSize.segmentedSmall : isBand ? Tokens.Component.Segmented.bandHeight : ComponentSize.segmented
    }

    /// Selected label 700 (the bold face), others 600.
    @ViewBuilder private func label(_ text: String, isOn: Bool) -> some View {
        let size: CGFloat = isBand ? 16 : TypeStyle.labelLarge.size
        let line: CGFloat = isBand ? 20 : TypeStyle.labelLarge.lineHeight
        Text(text).typeFace(isOn ? .figureMedium : .labelLarge, size: size, lineHeight: line)
    }
}

/// Segmented control living inside the header band (white 62 % track).
public struct BandSegmentedControl: View {
    private let options: [String]
    @Binding private var selection: Int

    public init(options: [String], selection: Binding<Int>) {
        self.options = options
        _selection = selection
    }

    public var body: some View { SegmentedControl(options: options, selection: $selection, placement: .band) }
}

/// Icon-only segmented control (Settings › Giao diện): 40pt track, 3pt padding, 36pt segments, 20pt icons.
public struct IconSegmentedControl: View {
    public struct Option: Sendable {
        public let icon: String
        public let accessibilityLabel: String

        public init(icon: String, accessibilityLabel: String) {
            self.icon = icon
            self.accessibilityLabel = accessibilityLabel
        }
    }

    private let options: [Option]
    private let placement: SegmentPlacement
    @Binding private var selection: Int
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Namespace private var thumb

    public init(options: [Option], selection: Binding<Int>, placement: SegmentPlacement = .card) {
        self.options = options
        _selection = selection
        self.placement = placement
    }

    public var body: some View {
        HStack(spacing: 2) {
            ForEach(options.indices, id: \.self) { index in
                let isOn = index == selection
                Button {
                    withAnimation(Motion.standard(reduceMotion: reduceMotion)) { selection = index }
                } label: {
                    Image(systemName: options[index].icon)
                        .font(.system(size: ComponentSize.iconSmall))
                        .foregroundStyle(isOn ? AppColor.primary : AppColor.onSurfaceVariant)
                        .frame(width: 36, height: 34)
                        .background { if isOn { SegmentThumb(namespace: thumb) } }
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(options[index].accessibilityLabel)
                .accessibilityAddTraits(isOn ? [.isSelected, .isButton] : .isButton)
            }
        }
        .padding(3)
        .segmentTrack()
    }
}

private struct SegmentThumb: View {
    let namespace: Namespace.ID

    var body: some View {
        Capsule().fill(AppColor.segmentThumb)
            .elevation(.segment)
            .matchedGeometryEffect(id: "thumb", in: namespace)
    }
}

extension View {
    fileprivate func segmentTrack() -> some View { background(Capsule().fill(AppColor.segmentTrack)) }
}

#Preview("Segments") {
    VStack(spacing: Spacing.lg) {
        SegmentedControl(options: ["Chia đều", "Một người", "Tuỳ chỉnh"], selection: .constant(1))
        SegmentedControl(options: ["Tuần", "Tháng"], selection: .constant(0), placement: .card, isSmall: true)
        BandSegmentedControl(options: ["Tuần", "Tháng", "Năm"], selection: .constant(1))
            .padding().background(AppColor.headerBand)
        IconSegmentedControl(options: [
            .init(icon: Icon.themeSystem, accessibilityLabel: "Theo hệ thống"),
            .init(icon: Icon.themeLight, accessibilityLabel: "Sáng"),
            .init(icon: Icon.themeDark, accessibilityLabel: "Tối"),
        ], selection: .constant(0))
    }
    .padding()
    .background(AppColor.contentTray)
}
