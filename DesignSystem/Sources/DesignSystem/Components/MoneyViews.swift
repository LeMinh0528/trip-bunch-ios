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
    private let color: Color
    private let style: TypeStyle
    @ScaledMetric private var size: CGFloat

    public init(_ text: String, tone: MoneyTone = .neutral, style: TypeStyle = .bodyMedium) {
        self.init(text, color: tone.color, style: style)
    }

    /// A fixed colour instead of the tone's (white on the balance card).
    public init(_ text: String, color: Color, style: TypeStyle = .bodyMedium) {
        self.text = text
        self.color = color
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
        .foregroundStyle(color)
    }
}

/// Signature balance card (DESIGN "Thẻ số dư", design-01): a solid polymer-note card — `balanceOwed` (blue 20.000) when
/// owed or settled, `balanceDebt` (red-orange 200.000) when owing — with the guilloche security pattern, white text:
/// 32pt white 16 % direction tile, caption, the "›" disc (18 % white into the card colour), the signed 36/44 700
/// tabular amount, then the hint under a white 22 % rule. `leading` (an avatar) puts the 30/38 amount on its row (SCR-014).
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

    private var isDebt: Bool { tone == .negative }

    public var body: some View {
        Button { action?() } label: {
            VStack(alignment: .leading, spacing: 6) {
                if Leading.self != EmptyView.self {
                    // wireframe SCR-014 `.card.balance .row`: avatar, caption (Body Small) over the 30/38 amount.
                    HStack(spacing: Spacing.md) {
                        leading
                        VStack(alignment: .leading, spacing: 0) {
                            Text(caption).typeStyle(.bodySmall).foregroundStyle(AppColor.onBalanceCardMuted)
                            Text(amount).font(TypeStyle.displaySmall.font(size: B.avatarFigureSize)).monospacedDigit()
                                .tracking(-0.02 * B.avatarFigureSize)
                                .foregroundStyle(AppColor.onBalanceCard).lineLimit(1)
                                .minimumScaleFactor(Tokens.Adaptation.AmountFit.minScale)
                                .frame(minHeight: B.avatarFigureLine)
                        }
                    }
                } else {
                    HStack(spacing: Spacing.md) {
                        if tone != .neutral {
                            Image(systemName: tone == .positive ? Icon.arrowDownLeft : Icon.arrowUpRight)
                                .font(.system(size: 16, weight: .semibold))
                                .frame(width: B.tile, height: B.tile)
                                .background(AppColor.balanceIconTile, in: RoundedRectangle(cornerRadius: Radius.icon))
                        }
                        Text(caption).typeStyle(.balanceLabel)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        if action != nil {
                            Image(systemName: Icon.chevronRight)
                                .font(.system(size: 14, weight: .semibold))
                                .frame(width: B.go, height: B.go)
                                .background(AppColor.balanceGoDisc(isDebt: isDebt), in: Circle())
                        }
                    }
                    .foregroundStyle(AppColor.onBalanceCard)
                    MoneyText(amount, color: AppColor.onBalanceCard, style: .displaySmall)
                }
                if let hint {
                    Text(hint).typeStyle(.bodySmall).foregroundStyle(AppColor.onBalanceCardMuted)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.top, 10)
                        .overlay(alignment: .top) { Rectangle().fill(AppColor.balanceHintRule).frame(height: 1) }
                        .padding(.top, Spacing.xs)
                }
            }
            .padding(Spacing.lg)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background {
                AppColor.balanceCard(isDebt: isDebt)
                    .overlay { GuillochePattern().accessibilityHidden(true) }
            }
            .clipShape(RoundedRectangle(cornerRadius: Radius.card))
        }
        .buttonStyle(.plain)
        // Not `.disabled`: that dims the whole card when it has no action (SCR-014).
        .allowsHitTesting(action != nil)
        .accessibilityElement(children: .combine)
    }
}

/// Guilloche security pattern of the polymer notes (`--guilloche` in docs/design-01/wireframe.css,
/// `component.balanceCard.guilloche*`): white strokes on a 360×150 frame scaled like `xMaxYMid slice` (fills the card,
/// anchored right): 9 pairs of interlaced sine waves (one at `guillocheAlpha`, its counter-phase at
/// `guillocheAlphaStrong`), a rosette of 12 ellipses 30×11 every 15° around (322, 70) with a r6 circle, and a dotted
/// rule at y 146. Also used on the Settings profile card.
public struct GuillochePattern: View {
    /// (baseline y, half wavelength, amplitude of the faint wave; the strong one is the same wave mirrored).
    private static let waves: [(y: CGFloat, half: CGFloat, amp: CGFloat)] = [
        (14, 25, 20), (30, 22.5, -18), (42, 30, 22), (58, 17.5, -14), (72, 27.5, 26),
        (88, 22.5, -20), (100, 35, 24), (116, 20, -16), (128, 30, 18),
    ]
    private static let frame = CGSize(width: 360, height: 150)

    public init() {}

    public var body: some View {
        Canvas { context, size in
            let scale = max(size.width / Self.frame.width, size.height / Self.frame.height)
            context.translateBy(x: size.width - Self.frame.width * scale, y: (size.height - Self.frame.height * scale) / 2)
            context.scaleBy(x: scale, y: scale)
            let stroke = StrokeStyle(lineWidth: B.guillocheStroke)
            func draw(_ path: Path, _ alpha: CGFloat, _ style: StrokeStyle = stroke) {
                context.stroke(path, with: .color(.white.opacity(alpha)), style: style)
            }
            for wave in Self.waves {
                draw(Self.sine(wave.y, wave.half, wave.amp), B.guillocheAlpha)
                draw(Self.sine(wave.y, wave.half, -wave.amp), B.guillocheAlphaStrong)
            }
            let center = CGPoint(x: 322, y: 70)
            var rosette = Path()
            for step in 0..<12 {
                let turn = CGAffineTransform(translationX: center.x, y: center.y).rotated(by: CGFloat(step) * .pi / 12)
                rosette.addPath(Path(ellipseIn: CGRect(x: -30, y: -11, width: 60, height: 22)), transform: turn)
            }
            rosette.addEllipse(in: CGRect(x: center.x - 6, y: center.y - 6, width: 12, height: 12))
            draw(rosette, B.guillocheRosetteAlpha)
            var rule = Path()
            rule.move(to: CGPoint(x: 0, y: 146))
            rule.addLine(to: CGPoint(x: Self.frame.width, y: 146))
            draw(rule, B.guillocheDotAlpha, StrokeStyle(lineWidth: B.guillocheStroke, dash: [1, 2]))
        }
    }

    /// `M-40 y q half amp 2·half 0 t 2·half 0 …` until past the right edge: quadratic arcs, the control point
    /// alternating above / below the baseline.
    private static func sine(_ y: CGFloat, _ half: CGFloat, _ amp: CGFloat) -> Path {
        var path = Path()
        var x: CGFloat = -40
        var sign: CGFloat = 1
        path.move(to: CGPoint(x: x, y: y))
        while x < frame.width {
            path.addQuadCurve(to: CGPoint(x: x + 2 * half, y: y), control: CGPoint(x: x + half, y: y + sign * amp))
            x += 2 * half
            sign = -sign
        }
        return path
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

/// Totals card (design-01 "Thẻ 3 tổng", SCR-010: Tổng chi / Tổng đóng quỹ / Trung bình mỗi người): equal columns
/// split by 1pt outline-variant rules, each a 11.5/15 on-surface-variant label (2 lines reserved) over a 13/20 700
/// tabular ink figure. Accessibility text sizes: one label · figure row per total instead (no room for columns).
public struct TotalsCard: View {
    private typealias T = Tokens.Component.TotalsCard
    private let items: [(label: String, value: String)]
    @Environment(\.dynamicTypeSize) private var typeSize

    public init(_ items: [(label: String, value: String)]) { self.items = items }

    public var body: some View {
        if typeSize.isAccessibilitySize {
            Card {
                ForEach(items.indices, id: \.self) { index in
                    VStack(alignment: .leading, spacing: 2) {
                        Text(items[index].label).typeStyle(.bodySmall).foregroundStyle(AppColor.onSurfaceVariant)
                        Text(items[index].value).typeStyle(.figureMedium).foregroundStyle(AppColor.onSurface)
                    }
                    .accessibilityElement(children: .combine)
                }
            }
        } else {
            Card(padding: 0) {
                HStack(alignment: .top, spacing: 0) {
                    ForEach(items.indices, id: \.self) { index in
                        if index > 0 { Rectangle().fill(AppColor.outlineVariant).frame(width: 1) }
                        VStack(alignment: .leading, spacing: Spacing.xs) {
                            Text(items[index].label)
                                .typeFace(.bodySmall, size: T.labelSize, lineHeight: T.labelLine)
                                .foregroundStyle(AppColor.onSurfaceVariant)
                                .frame(minHeight: T.labelLine * 2, alignment: .topLeading)
                            Text(items[index].value)
                                .typeFace(.figureMedium, size: T.figureSize, lineHeight: T.figureLine, tracking: -0.02 * T.figureSize)
                                .monospacedDigit()
                                .foregroundStyle(AppColor.onSurface)
                                .lineLimit(1)
                                .minimumScaleFactor(Tokens.Adaptation.AmountFit.minScale)
                        }
                        .padding(.leading, T.columnStart)
                        .padding(.trailing, Spacing.sm)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .accessibilityElement(children: .combine)
                    }
                }
                .fixedSize(horizontal: false, vertical: true)
                .padding(.vertical, Spacing.md)
            }
        }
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
            BalanceCard(caption: "Bạn đã cân bằng", amount: "0đ", tone: .neutral) {}
            BalanceCard(caption: "Bạn đang được nợ", amount: "+350.000đ", tone: .positive, hint: "Xem từng khoản tạo nên số dư") {}
            BalanceCard(caption: "Bạn đang nợ", amount: "\u{2212}123.456.789đ", tone: .negative, hint: "Xem từng khoản tạo nên số dư") {}
            BalanceCard(caption: "Lan đang nợ", amount: "\u{2212}$25.00", tone: .negative, leading: {
                MemberAvatar(name: "Lan", seed: "l")
            })
            FromToLabel(from: "Lan", to: "Minh")
            TotalsCard([("Tổng chi", "6.400.000đ"), ("Tổng đóng quỹ", "3.000.000đ"), ("Trung bình mỗi người", "1.600.000đ")])
            Meter(numerator: 6_400_000, denominator: 4_200_000)
            Meter(numerator: 1, denominator: 3)
            HStack { StatTile(value: "12", label: "khoản chi"); StatTile(value: "4", label: "người") }
        }
        .padding()
    }
    .background(AppColor.contentTray)
}
