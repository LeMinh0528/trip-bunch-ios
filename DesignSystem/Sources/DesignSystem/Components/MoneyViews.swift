import SwiftUI

/// Colour of a money amount (DESIGN "Signed Money Rule": + green, − red, zero and unsigned totals ink).
public enum MoneyTone: Sendable {
    case neutral, positive, negative

    var color: Color {
        switch self {
        case .neutral: AppColor.onSurface
        case .positive: AppColor.positive
        case .negative: AppColor.negative
        }
    }
}

/// An already formatted money amount, tabular, one line.
public struct MoneyText: View {
    private let text: String
    private let tone: MoneyTone
    private let style: TypeStyle

    public init(_ text: String, tone: MoneyTone = .neutral, style: TypeStyle = .body) {
        self.text = text
        self.tone = tone
        self.style = style
    }

    public var body: some View {
        Text(text)
            .typeStyle(style)
            .foregroundStyle(tone.color)
            .lineLimit(1)
            .minimumScaleFactor(0.7)
    }
}

/// Signature balance card (DESIGN "Balance Card"): caption over the hero amount, signed, with chevron.
public struct BalanceCard<Leading: View>: View {
    private let caption: String
    private let amount: String
    private let tone: MoneyTone
    private let leading: Leading
    private let action: (() -> Void)?

    /// `amount`: the signed balance, already formatted.
    public init(
        caption: String, amount: String, tone: MoneyTone, @ViewBuilder leading: () -> Leading = { EmptyView() },
        action: (() -> Void)? = nil
    ) {
        self.caption = caption
        self.amount = amount
        self.tone = tone
        self.leading = leading()
        self.action = action
    }

    public var body: some View {
        Button { action?() } label: {
            Card(style: .highlight) {
                HStack(spacing: Spacing.md) {
                    leading
                    VStack(alignment: .leading, spacing: 2) {
                        Text(caption).typeStyle(.caption).foregroundStyle(AppColor.onSurfaceMuted)
                        MoneyText(amount, tone: tone, style: .amountLarge)
                    }
                    Spacer()
                    if action != nil {
                        Image(systemName: Icon.chevronRight).foregroundStyle(AppColor.onSurfaceMuted)
                    }
                }
            }
        }
        .buttonStyle(.plain)
        .disabled(action == nil)
        .accessibilityElement(children: .combine)
    }
}

/// "Lan → Minh": who moves money to whom (plan rows, transfers).
public struct FromToLabel: View {
    private let from: String
    private let to: String

    public init(from: String, to: String) {
        self.from = from
        self.to = to
    }

    public var body: some View {
        HStack(spacing: Spacing.xs) {
            Text(from)
            Image(systemName: Icon.arrowRight).imageScale(.small).foregroundStyle(AppColor.onSurfaceMuted)
            Text(to)
        }
        .lineLimit(1)
        .accessibilityElement(children: .combine)
    }
}

/// 6pt hairline track with teal fill (DESIGN "Meters"); red fill when over 100 %.
public struct Meter: View {
    private let perMille: Int64
    private let isOver: Bool

    /// `numerator / denominator` as an integer per-mille, clamped to 0…1000; only geometry uses CGFloat.
    public init(numerator: Int64, denominator: Int64) {
        isOver = denominator > 0 && numerator > denominator
        guard denominator > 0, numerator > 0 else {
            perMille = 0
            return
        }
        let ratio: Int64 = numerator >= denominator ? 1000
            : denominator >= 1000 ? numerator / (denominator / 1000) : numerator * 1000 / denominator
        perMille = min(1000, ratio)
    }

    public var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule().fill(AppColor.outline)
                Capsule().fill(isOver ? AppColor.negative : AppColor.primary).frame(width: proxy.size.width * CGFloat(perMille) / 1000)
            }
        }
        .frame(height: 6)
        .accessibilityHidden(true)
    }
}

#Preview("Money") {
    VStack(alignment: .leading, spacing: Spacing.md) {
        MoneyText("+350.000đ", tone: .positive, style: .amountLarge)
        MoneyText("\u{2212}1.300.000đ", tone: .negative)
        MoneyText("0đ")
        MoneyText("$25.00")
        MoneyText("123.456.789.000đ", style: .amountMedium)
        BalanceCard(caption: "Bạn đang được nợ", amount: "+350.000đ", tone: .positive) {}
        FromToLabel(from: "Lan", to: "Minh")
        Meter(numerator: 6_400_000, denominator: 4_200_000)
        Meter(numerator: 1, denominator: 3)
    }
    .padding()
    .background(AppColor.background)
}
