import SwiftUI

/// Bar chart of DESIGN "Charts": teal-mist bars, the peak (or selected) bar in teal with its label,
/// axis labels 11pt muted. Values are integers (minor units); heights are drawn relative to the max.
public struct BarChart: View {
    public struct Bar: Identifiable, Sendable {
        public let id: Int
        public let value: Int64
        /// Axis label under the bar; empty to skip (dense month charts label every 7th day).
        public let axisLabel: String
        /// Text shown above the bar when highlighted ("15/11 · 1.100.000đ").
        public let valueLabel: String

        public init(id: Int, value: Int64, axisLabel: String, valueLabel: String) {
            self.id = id
            self.value = value
            self.axisLabel = axisLabel
            self.valueLabel = valueLabel
        }
    }

    private let bars: [Bar]
    @State private var selected: Int?

    public init(bars: [Bar]) { self.bars = bars }

    public var body: some View {
        let maxValue = max(bars.map(\.value).max() ?? 0, 1)
        let peak = bars.max { $0.value < $1.value }?.id
        let highlighted = selected ?? peak
        VStack(spacing: Spacing.xs) {
            if let bar = bars.first(where: { $0.id == highlighted }), bar.value > 0 {
                Text(bar.valueLabel).typeStyle(.micro).foregroundStyle(AppColor.primary)
                    .frame(maxWidth: .infinity, alignment: .center)
            }
            GeometryReader { proxy in
                HStack(alignment: .bottom, spacing: bars.count > 14 ? 2 : 6) {
                    ForEach(bars) { bar in
                        let ratio = CGFloat(bar.value) / CGFloat(maxValue)
                        RoundedRectangle(cornerRadius: 3)
                            .fill(bar.id == highlighted ? AppColor.primary : AppColor.primaryContainer)
                            .frame(height: max(3, proxy.size.height * ratio))
                            .frame(maxWidth: .infinity)
                            .contentShape(Rectangle())
                            .onTapGesture { selected = bar.id }
                            .accessibilityElement()
                            .accessibilityLabel(bar.valueLabel)
                    }
                }
            }
            .frame(height: 96)
            HStack(spacing: bars.count > 14 ? 2 : 6) {
                ForEach(bars) { bar in
                    Text(bar.axisLabel).typeStyle(.micro).foregroundStyle(AppColor.onSurfaceMuted)
                        .lineLimit(1).fixedSize().frame(maxWidth: .infinity)
                }
            }
        }
    }
}

#Preview("Bar chart") {
    BarChart(bars: (0..<7).map { index in
        BarChart.Bar(id: index, value: Int64([0, 200_000, 1_100_000, 0, 300_000, 0, 50_000][index]),
                     axisLabel: ["T2", "T3", "T4", "T5", "T6", "T7", "CN"][index], valueLabel: "\(index)")
    })
    .padding()
}
