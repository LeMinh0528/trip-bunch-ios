import SwiftUI

/// Hairline track with a white thumb (DESIGN "Segmented control"). Generic over the option index.
public struct SegmentedControl: View {
    private let options: [String]
    @Binding private var selection: Int
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(options: [String], selection: Binding<Int>) {
        self.options = options
        _selection = selection
    }

    public var body: some View {
        HStack(spacing: 0) {
            ForEach(options.indices, id: \.self) { index in
                let isOn = index == selection
                Button { selection = index } label: {
                    Text(options[index])
                        .typeStyle(isOn ? .label : .caption)
                        .foregroundStyle(isOn ? AppColor.onPrimaryContainer : AppColor.onSurfaceMuted)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                        .frame(maxWidth: .infinity, minHeight: 34)
                        .background {
                            if isOn {
                                RoundedRectangle(cornerRadius: 9).fill(AppColor.surface)
                                    .shadow(color: Color.black.opacity(0.12), radius: 1.5, y: 1)
                            }
                        }
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isOn ? [.isSelected, .isButton] : .isButton)
            }
        }
        .padding(3)
        .background(AppColor.outline, in: RoundedRectangle(cornerRadius: Radius.md))
        .animation(Motion.standard(reduceMotion: reduceMotion), value: selection)
    }
}

/// Segmented control living inside the teal band (translucent-white track).
public struct BandSegmentedControl: View {
    private let options: [String]
    @Binding private var selection: Int
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(options: [String], selection: Binding<Int>) {
        self.options = options
        _selection = selection
    }

    public var body: some View {
        HStack(spacing: 0) {
            ForEach(options.indices, id: \.self) { index in
                let isOn = index == selection
                Button { selection = index } label: {
                    Text(options[index])
                        .typeStyle(.label)
                        .foregroundStyle(isOn ? AppColor.primary : AppColor.onPrimary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                        .frame(maxWidth: .infinity, minHeight: 34)
                        .background { if isOn { RoundedRectangle(cornerRadius: 9).fill(Color.white) } }
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isOn ? [.isSelected, .isButton] : .isButton)
            }
        }
        .padding(3)
        .background(Color.white.opacity(0.14), in: RoundedRectangle(cornerRadius: Radius.md))
        .animation(Motion.standard(reduceMotion: reduceMotion), value: selection)
    }
}

#Preview("Segments") {
    VStack(spacing: Spacing.lg) {
        SegmentedControl(options: ["Chia đều", "Một người", "Tuỳ chỉnh"], selection: .constant(1))
        BandSegmentedControl(options: ["Tuần", "Tháng", "Năm"], selection: .constant(1))
            .padding().background(AppColor.primary)
    }
    .padding()
}
