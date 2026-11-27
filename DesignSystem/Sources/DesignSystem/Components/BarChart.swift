import SwiftUI

/// Bar chart (DESIGN "Biểu đồ"): secondary-container bars, the peak (or selected) bar primary with its value,
/// no horizontal grid, Label Small on-surface-variant axis. Values are integers (minor units); heights are drawn relative to the max.
/// ≤ 7 bars: 6pt gaps; 8–31: every bar fits the width, 3pt gaps / 3pt corners, 0 = 3pt stub (SCR-013 Round 27);
/// > 31: scrolls sideways inside the card, 6pt bars, opens at the first bar, right edge fades out.
/// Tap a bar → its label + primary; tap it again or outside the bars → back to the peak.
public struct BarChart: View {
    public struct Bar: Identifiable, Sendable {
        public let id: Int
        public let value: Int64
        /// Axis label centred under the bar; empty to skip (dense charts label only some days).
        public let axisLabel: String
        /// Text shown above the bar when highlighted ("15/11 · 1.100.000đ").
        public let valueLabel: String
        /// VoiceOver text of the bar ("Ngày 6, 06/12: 2.450.000đ"); defaults to `valueLabel`.
        public let accessibilityLabel: String

        public init(id: Int, value: Int64, axisLabel: String, valueLabel: String, accessibilityLabel: String? = nil) {
            self.id = id
            self.value = value
            self.axisLabel = axisLabel
            self.valueLabel = valueLabel
            self.accessibilityLabel = accessibilityLabel ?? valueLabel
        }
    }

    private static let plotHeight: CGFloat = 80
    /// Room above the plot for the value label of the tallest bar (16pt label + 2pt + air; wireframe `.card.sect .chart` 22).
    private static let labelSpace: CGFloat = 20
    private static let scrollingBarWidth: CGFloat = 6

    private let bars: [Bar]
    private let showsBaseline: Bool
    @State private var selected: Int?
    @State private var width: CGFloat = 0
    @State private var labelWidth: CGFloat = 0

    /// `showsBaseline: false` in the Đã thanh toán card (Round 6: no axis line there).
    public init(bars: [Bar], showsBaseline: Bool = true) {
        self.bars = bars
        self.showsBaseline = showsBaseline
    }

    private var isDense: Bool { bars.count > 7 }
    private var gap: CGFloat { isDense ? 3 : 6 }

    public var body: some View {
        Group {
            if bars.count > 31 {
                ScrollView(.horizontal, showsIndicators: false) {
                    plot(width: CGFloat(bars.count) * (Self.scrollingBarWidth + gap) - gap)
                        .padding(.horizontal, Spacing.lg)
                }
                .mask {
                    HStack(spacing: 0) {
                        Color.black
                        LinearGradient(colors: [.black, .clear], startPoint: .leading, endPoint: .trailing).frame(width: Spacing.xl)
                    }
                }
                // Scrolls edge to edge of the card (its 16pt padding), so the first / last axis labels are not cut.
                .padding(.horizontal, -Spacing.lg)
            } else {
                plot(width: width)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background {
                        GeometryReader { proxy in
                            Color.clear
                                .onAppear { width = proxy.size.width }
                                .onChange(of: proxy.size.width) { width = $0 }
                        }
                    }
            }
        }
        .contentShape(Rectangle())
        .onTapGesture { selected = nil }  // outside the bars → back to the peak
        .accessibilityElement(children: .contain)
    }

    private func plot(width: CGFloat) -> some View {
        let count = CGFloat(max(bars.count, 1))
        let barWidth = max(0, (width - gap * (count - 1)) / count)
        let maxValue = max(bars.map(\.value).max() ?? 0, 1)
        let stub: CGFloat = isDense ? 3 : 4
        let peak = bars.filter { $0.value > 0 }.max { $0.value < $1.value }?.id
        let highlighted = selected ?? peak
        let gap = gap
        func center(_ index: Int) -> CGFloat { CGFloat(index) * (barWidth + gap) + barWidth / 2 }
        func height(_ bar: Bar) -> CGFloat {
            bar.value == 0 ? stub : max(stub, Self.plotHeight * CGFloat(bar.value) / CGFloat(maxValue))
        }
        return VStack(alignment: .leading, spacing: Spacing.xs) {
            HStack(alignment: .bottom, spacing: gap) {
                ForEach(Array(bars.enumerated()), id: \.element.id) { _, bar in
                    let isOn = bar.id == highlighted
                    BarShape(top: isDense ? 3 : 6, bottom: isDense ? 1 : 2)
                        // 0đ days are outline-variant stubs on the axis (Round 6 / Round 27 `.bars i.zero`).
                        .fill(isOn ? AppColor.primary : (bar.value == 0 ? AppColor.outlineVariant : AppColor.secondaryContainer))
                        .frame(width: barWidth, height: height(bar))
                        .frame(maxHeight: .infinity, alignment: .bottom)
                        .contentShape(Rectangle())  // the whole column is the tap target, not only the bar
                        .onTapGesture { selected = isOn ? nil : bar.id }
                        .accessibilityElement()
                        .accessibilityLabel(bar.accessibilityLabel)
                }
            }
            .frame(width: width, height: Self.plotHeight, alignment: .leading)
            .overlay(alignment: .bottomLeading) {
                if let index = bars.firstIndex(where: { $0.id == highlighted }) {
                    // 2pt above its bar, centred, but pushed inside the plot near either edge (`.peak.l` / `.peak.r`).
                    VStack(alignment: .leading, spacing: 2) {
                        Text(bars[index].valueLabel).typeStyle(.labelSmall).foregroundStyle(AppColor.onPrimaryContainer)
                            .dynamicTypeSize(...DynamicTypeSize.xxxLarge)  // axis-like label: capped so it stays in the card
                            .fixedSize()
                            .background {
                                GeometryReader { proxy in
                                    Color.clear
                                        .onAppear { labelWidth = proxy.size.width }
                                        .onChange(of: proxy.size.width) { labelWidth = $0 }
                                }
                            }
                        Color.clear.frame(width: 0, height: height(bars[index]))
                    }
                    .offset(x: min(max(0, center(index) - labelWidth / 2), max(0, width - labelWidth)))
                    .accessibilityHidden(true)
                }
            }
            .padding(.top, Self.labelSpace)
            .padding(.bottom, 2)
            .overlay(alignment: .bottom) { if showsBaseline { RowDivider() } }
            // Axis: each label centred under its bar (wireframe `.axis.at`); the placeholder only sets the row height.
            Text(verbatim: "00/00").typeStyle(.labelSmall).dynamicTypeSize(...DynamicTypeSize.xxxLarge).hidden()
                .frame(width: width, alignment: .leading)
                .overlay(alignment: .topLeading) {
                    ForEach(Array(bars.enumerated()), id: \.element.id) { index, bar in
                        if !bar.axisLabel.isEmpty {
                            Text(bar.axisLabel).typeStyle(.labelSmall).foregroundStyle(AppColor.onSurfaceVariant)
                                .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                                .monospacedDigit().fixedSize()
                                .frame(width: 0)  // centred on x = 0, then moved under its bar
                                .offset(x: center(index))
                        }
                    }
                }
                .accessibilityHidden(true)
        }
    }
}

/// Bar with rounded top and bottom corners (`.bars i` 6/2, `.bars.dense i` 3/1).
private struct BarShape: Shape {
    let top: CGFloat
    let bottom: CGFloat

    func path(in rect: CGRect) -> Path {
        let top = min(self.top, rect.height / 2, rect.width / 2)
        let bottom = min(self.bottom, rect.height / 2, rect.width / 2)
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.maxY - bottom))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.minY + top))
        path.addQuadCurve(to: CGPoint(x: rect.minX + top, y: rect.minY), control: CGPoint(x: rect.minX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX - top, y: rect.minY))
        path.addQuadCurve(to: CGPoint(x: rect.maxX, y: rect.minY + top), control: CGPoint(x: rect.maxX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY - bottom))
        path.addQuadCurve(to: CGPoint(x: rect.maxX - bottom, y: rect.maxY), control: CGPoint(x: rect.maxX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX + bottom, y: rect.maxY))
        path.addQuadCurve(to: CGPoint(x: rect.minX, y: rect.maxY - bottom), control: CGPoint(x: rect.minX, y: rect.maxY))
        path.closeSubpath()
        return path
    }
}

#Preview("Bar chart") {
    BarChart(bars: (0..<7).map { index in
        BarChart.Bar(id: index, value: Int64([0, 200_000, 1_100_000, 0, 300_000, 0, 50_000][index]),
                     axisLabel: ["T2", "T3", "T4", "T5", "T6", "T7", "CN"][index], valueLabel: "\(index)")
    })
    .padding()
}
