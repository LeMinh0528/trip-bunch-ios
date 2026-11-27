import SwiftUI

/// Where a segmented control sits; the track changes so it never matches its ground (DESIGN "Segmented").
public enum SegmentPlacement: Sendable {
    /// On the content tray: primary 9 % track with a 1pt primary 14 % inner ring.
    case tray
    /// Inside the header band: white 62 % track, no ring.
    case band
    /// Inside a card, block or sheet: white track with a 1pt outline-variant inner ring.
    case card
}

/// TripBunch segmented control (not the M3 outlined one): a pill track with a sliding primary thumb.
/// 44pt (36pt `isSmall`), 4pt (3pt) padding, 2pt between segments; colour change 300ms standard easing.
public struct SegmentedControl: View {
    private let options: [String]
    private let placement: SegmentPlacement
    private let isSmall: Bool
    @Binding private var selection: Int
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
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
                    label(options[index])
                        .foregroundStyle(isOn ? AppColor.onPrimary : AppColor.onSecondaryContainer)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                        .padding(.horizontal, Spacing.sm)
                        .frame(maxWidth: .infinity, minHeight: trackHeight - trackPadding * 2)
                        .background { if isOn { SegmentThumb(namespace: thumb) } }
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isOn ? [.isSelected, .isButton] : .isButton)
            }
        }
        .padding(trackPadding)
        .segmentTrack(placement)
    }

    /// Band = root header (`color.rootHeader`): 56pt track, 5pt padding, 16/20 semibold labels.
    private var isBand: Bool { placement == .band && !isSmall }
    private var trackPadding: CGFloat { isSmall ? 3 : isBand ? Tokens.Component.Segmented.bandInset : Spacing.xs }
    private var trackHeight: CGFloat {
        isSmall ? ComponentSize.segmentedSmall : isBand ? Tokens.Component.Segmented.bandHeight : ComponentSize.segmented
    }

    @ViewBuilder private func label(_ text: String) -> some View {
        if isBand {
            Text(text).typeFace(.titleCard, size: 16, lineHeight: 20)
        } else {
            Text(text).typeStyle(.labelLarge)
        }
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
                        .foregroundStyle(isOn ? AppColor.onPrimary : AppColor.onSecondaryContainer)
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
        .segmentTrack(placement)
    }
}

private struct SegmentThumb: View {
    let namespace: Namespace.ID

    var body: some View {
        Capsule().fill(AppColor.primary)
            .elevation(.segment)
            .matchedGeometryEffect(id: "thumb", in: namespace)
    }
}

extension View {
    fileprivate func segmentTrack(_ placement: SegmentPlacement) -> some View {
        background {
            switch placement {
            case .tray:
                Capsule().fill(AppColor.segmentTrackInCard)
                    .overlay(Capsule().fill(AppColor.segmentTrack))
                    .overlay(Capsule().strokeBorder(AppColor.segmentTrackStroke, lineWidth: 1))
            case .band:
                Capsule().fill(AppColor.segmentTrackOnBand)
                    .shadow(color: AppColor.dynamic(0x004F54, 0x000000, lightAlpha: 0.10, darkAlpha: 0), radius: 7, y: 4)
            case .card:
                Capsule().fill(AppColor.segmentTrackInCard)
                    .overlay(Capsule().strokeBorder(AppColor.outlineVariant, lineWidth: 1))
            }
        }
    }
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
