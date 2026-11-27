import SwiftUI

private typealias B = Tokens.Component.BalanceCard

/// Colour of a money amount (DESIGN "Signed Money Rule": + success, − error, zero and unsigned totals on-surface).
public enum MoneyTone: Sendable {
    case neutral, positive, negative
    /// A big figure with no data yet (Đã thanh toán at 0đ): outline.
    case muted

    var color: Color {
        switch self {
        case .neutral: AppColor.onSurface
        case .muted: AppColor.outline
        case .positive: AppColor.success
        case .negative: AppColor.error
        }
    }
}

/// An already formatted money amount, tabular, one line, never cut with "…" (`adaptation.amountFit`): full size if
/// it fits, else shrunk to 70 %, else 70 % wrapping onto a second line.
public struct MoneyText: View {
    private let text: String
    private let tone: MoneyTone
    private let style: TypeStyle
    @ScaledMetric private var size: CGFloat

    public init(_ text: String, tone: MoneyTone = .neutral, style: TypeStyle = .bodyMedium) {
        self.text = text
        self.tone = tone
        self.style = style
        _size = ScaledMetric(wrappedValue: style.size, relativeTo: style.relativeTo)
    }

    public var body: some View {
        let small = style.font(size: size * Tokens.Adaptation.AmountFit.minScale)
        ViewThatFits(in: .horizontal) {
            Text(text).lineLimit(1)
            Text(text).font(small).lineLimit(1)
            Text(text).font(small).fixedSize(horizontal: false, vertical: true)
        }
        .typeStyle(style)
        .foregroundStyle(tone.color)
    }
}

/// Signature balance card (DESIGN "Thẻ số dư"): 135° wash from success-container 55 % (owed) / error-container 70 %
/// (owes) to white at 75 %, decorative 150pt ring, 32pt direction tile, caption 15/600, round "›" button, then the
/// signed 36/44 700 amount and the hint line. `leading` (an avatar) puts the 30/38 amount on its row (SCR-014).
public struct BalanceCard<Leading: View>: View {
    private let caption: String
    private let amount: String
    private let tone: MoneyTone
    private let hint: String?
    private let leading: Leading
    private let action: (() -> Void)?

    /// `amount`: the signed balance, already formatted.
    public init(
        caption: String, amount: String, tone: MoneyTone, hint: String? = nil,
        @ViewBuilder leading: () -> Leading = { EmptyView() }, action: (() -> Void)? = nil
    ) {
        self.caption = caption
        self.amount = amount
        self.tone = tone
        self.hint = hint
        self.leading = leading()
        self.action = action
    }

    public var body: some View {
        Button { action?() } label: {
            VStack(alignment: .leading, spacing: 6) {
                if Leading.self != EmptyView.self {
                    // wireframe SCR-014 `.card.balance .row`: avatar, caption (Body Small) over the 30/38 amount.
                    HStack(spacing: Spacing.md) {
                        leading
                        VStack(alignment: .leading, spacing: 0) {
                            Text(caption).typeStyle(.bodySmall).foregroundStyle(AppColor.onSurfaceVariant)
                            Text(amount).font(TypeStyle.displaySmall.font(size: 30)).monospacedDigit()
                                .foregroundStyle(tone.color).lineLimit(1).minimumScaleFactor(0.7)
                                .frame(minHeight: 38)
                        }
                    }
                } else {
                HStack(spacing: Spacing.md) {
                    if tone != .neutral {
                        Image(systemName: tone == .positive ? Icon.arrowDownLeft : Icon.arrowUpRight)
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(tone == .positive ? AppColor.onSuccess : AppColor.onError)
                            .frame(width: Tokens.Component.BalanceCard.tile, height: Tokens.Component.BalanceCard.tile)
                            .background(tone.color, in: RoundedRectangle(cornerRadius: Radius.icon))
                    }
                    Text(caption).typeStyle(.balanceLabel).foregroundStyle(AppColor.onSurface)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    if action != nil {
                        Image(systemName: Icon.chevronRight)
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(AppColor.onSurfaceVariant)
                            .frame(width: Tokens.Component.BalanceCard.go, height: Tokens.Component.BalanceCard.go)
                            .background(AppColor.raisedTile, in: Circle())
                            .elevation(.balanceGo)
                    }
                }
                MoneyText(amount, tone: tone, style: .displaySmall)
                }
                if let hint { Text(hint).typeStyle(.bodySmall).foregroundStyle(AppColor.onSurfaceVariant) }
            }
            .padding(Spacing.lg)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background { BalanceWash(tone: tone) }
            .clipShape(RoundedRectangle(cornerRadius: Radius.md))
            .panelShadow()
        }
        .buttonStyle(.plain)
        // Not `.disabled`: that dims the whole card when it has no action (SCR-014).
        .allowsHitTesting(action != nil)
        .accessibilityElement(children: .combine)
    }
}

private struct BalanceWash: View {
    let tone: MoneyTone

    var body: some View {
        let start: Color = switch tone {
        case .positive: AppColor.alpha(AppColor.successContainer, B.positiveWash, dark: B.positiveWashDark)
        case .negative: AppColor.alpha(AppColor.errorContainer, B.negativeWash, dark: B.negativeWashDark)
        case .neutral, .muted: AppColor.alpha(AppColor.secondaryContainer, B.positiveWash, dark: B.positiveWashDark)
        }
        ZStack(alignment: .bottomTrailing) {
            AppColor.card
            LinearGradient(stops: [.init(color: start, location: 0), .init(color: start.opacity(0), location: B.washEnd)],
                           startPoint: .topLeading, endPoint: .bottomTrailing)
            Circle().strokeBorder(AppColor.alpha(tone.color, B.ringAlpha, dark: B.ringAlphaDark), lineWidth: B.ringWidth)
                .frame(width: B.ring, height: B.ring)
                .offset(x: B.ringOffset[0], y: B.ringOffset[1])
        }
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
            Image(systemName: Icon.arrowRight).font(.system(size: ComponentSize.iconMeta)).foregroundStyle(AppColor.onSurfaceVariant)
            Text(to)
        }
        .lineLimit(1)
        .accessibilityElement(children: .combine)
    }
}

/// Meter (DESIGN "Biểu đồ & meter"): 4pt secondary-container track, primary fill; warning when over 100 %.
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
                Capsule().fill(AppColor.secondaryContainer)
                // `.meter.over`: warning fill.
                Capsule().fill(isOver ? AppColor.warning : AppColor.primary).frame(width: proxy.size.width * CGFloat(perMille) / 1000)
            }
        }
        .frame(height: 4)
        .accessibilityHidden(true)
    }
}

/// Stat tile (DESIGN "Ô thống kê"): secondary-container, 12pt corners, 10pt padding, 24/700 figure over a label.
public struct StatTile: View {
    private let value: String
    private let label: String

    public init(value: String, label: String) {
        self.value = value
        self.label = label
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(value).typeStyle(.figureLarge).lineLimit(1).minimumScaleFactor(0.7)
            Text(label).typeStyle(.bodySmall)
        }
        .foregroundStyle(AppColor.onSecondaryContainer)
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(AppColor.secondaryContainer, in: RoundedRectangle(cornerRadius: Radius.md))
        .accessibilityElement(children: .combine)
    }
}

#Preview("Money") {
    ScrollView {
        VStack(alignment: .leading, spacing: Spacing.md) {
            MoneyText("+350.000đ", tone: .positive, style: .displaySmall)
            MoneyText("\u{2212}1.300.000đ", tone: .negative)
            MoneyText("0đ")
            MoneyText("$25.00")
            BalanceCard(caption: "Bạn đang được nợ", amount: "+350.000đ", tone: .positive, hint: "Xem từng khoản tạo nên số dư") {}
            BalanceCard(caption: "Bạn đang nợ", amount: "\u{2212}123.456.789đ", tone: .negative, hint: "Xem từng khoản tạo nên số dư") {}
            BalanceCard(caption: "Lan đang nợ", amount: "\u{2212}$25.00", tone: .negative, leading: {
                MemberAvatar(name: "Lan", seed: "l")
            })
            FromToLabel(from: "Lan", to: "Minh")
            Meter(numerator: 6_400_000, denominator: 4_200_000)
            Meter(numerator: 1, denominator: 3)
            HStack { StatTile(value: "12", label: "khoản chi"); StatTile(value: "4", label: "người") }
        }
        .padding()
    }
    .background(AppColor.contentTray)
}
