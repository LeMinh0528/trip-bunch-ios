import CoreModel
import Money
import DesignSystem
import SwiftUI

// DesignSystem components fed with domain values: the same call sites as before the package split,
// the mapping (format, tone, symbol, tint, badge state) lives here.

extension MoneyTone {
    /// `.always` colours by sign (zero ink); `.none` is an unsigned ink total.
    public init(_ money: Money, sign: MoneyFormat.Sign) {
        self = switch (sign, money.amount.signum()) {
        case (.always, 1): .positive
        case (.always, -1): .negative
        default: .neutral
        }
    }
}

extension MoneyText {
    public init(_ money: Money, sign: MoneyFormat.Sign = .none, style: TypeStyle = .bodyMedium) {
        self.init(MoneyFormat.string(money, sign: sign), tone: MoneyTone(money, sign: sign), style: style)
    }
}

extension BalanceCard {
    public init(
        caption: String, balance: Money, hint: String? = nil, @ViewBuilder leading: () -> Leading = { EmptyView() },
        action: (() -> Void)? = nil
    ) {
        self.init(
            caption: caption, amount: MoneyFormat.string(balance, sign: .always), tone: MoneyTone(balance, sign: .always),
            hint: hint, leading: leading, action: action
        )
    }
}

extension KeyValueRow where Value == MoneyText {
    /// Convenience for money values.
    public init(_ label: String, money: Money, sign: MoneyFormat.Sign = .none, isEmphasized: Bool = false) {
        self.init(label, isEmphasized: isEmphasized) {
            MoneyText(money, sign: sign, style: isEmphasized ? .titleSmall : .bodyMedium)
        }
    }
}

extension ExpenseRow {
    public init(
        category: ExpenseCategory?, isTransfer: Bool, title: String, amount: Money, meta: String, myDelta: String? = nil,
        isRejected: Bool = false, @ViewBuilder tags: () -> Tags = { EmptyView() }
    ) {
        self.init(
            symbol: (category ?? .other).symbol, hue: (category ?? .other).hue, isTransfer: isTransfer, title: title, amount: MoneyFormat.string(amount),
            meta: meta, myDelta: myDelta, isRejected: isRejected, tags: tags
        )
    }
}

extension CategoryThumb {
    public init(_ category: ExpenseCategory, size: CGFloat = 40) { self.init(symbol: category.symbol, hue: category.hue, size: size) }
}

extension ExpenseCategory {
    /// Identity hue of the category tile (`color.hue.categoryMap`: food coral, drink pink, lodging violet,
    /// transport blue, sightseeing green, market pink, ticket amber, other teal).
    public var hue: Hue {
        switch self {
        case .food: .coral
        case .drinks, .coffee, .groceries, .shopping, .gift: .pink
        case .stay: .violet
        case .flight, .coach, .transport, .rental, .fuel: .blue
        case .sight, .tour: .green
        case .entertainment, .activity, .visa: .amber
        case .spa, .health, .laundry, .telecom, .insurance, .tips, .fees, .other: .teal
        }
    }
}

extension TripIconBadge {
    public init(icon: TripIconKey, color: TripColorKey, size: Size = .medium) {
        self.init(symbol: icon.symbol, tint: color.tint, size: size)
    }
}

extension TripCard {
    /// `meta`: one icon line per inner array (DESIGN "Dòng phụ có biểu tượng"); `people`: avatar stack bottom-right.
    public init(
        icon: TripIconKey, color: TripColorKey, title: String, statusTag: String? = nil, meta: [[IconMetaLine.Item]],
        people: [(name: String, seed: String)] = [], memberCount: Int? = nil, placeholders: Set<String> = [],
        isOngoing: Bool = false, dayChip: String? = nil,
        @ViewBuilder accessory: () -> Accessory = { EmptyView() }
    ) {
        self.init(
            symbol: icon.symbol, tint: color.tint, title: title, statusTag: statusTag, meta: meta, people: people,
            memberCount: memberCount, placeholders: placeholders, isOngoing: isOngoing, dayChip: dayChip, accessory: accessory
        )
    }
}

extension QrCodeScreen {
    public init(url: URL, tripTitle: String, icon: TripIconKey, color: TripColorKey, dates: String?, onClose: @escaping () -> Void) {
        self.init(url: url, tripTitle: tripTitle, symbol: icon.symbol, tint: color.tint, dates: dates, onClose: onClose)
    }
}

extension AmountField {
    public init(
        _ label: String?, text: Binding<String>, currency: CurrencyCode, error: String? = nil,
        onCurrencyTap: (() -> Void)? = nil
    ) {
        // Whole-unit currencies (VND…) show thousands grouped as typed ("150.000", wireframe SCR-007/011); the
        // ViewModel still receives plain digits, so "150.000" is never parsed as 150 with decimals.
        let shown = Currency.exponent(currency) == 0 ? Binding(
            get: { MoneyFormat.groupedDigits(text.wrappedValue) },
            set: { text.wrappedValue = $0.filter(\.isNumber) }
        ) : text
        self.init(label, text: shown, currencyCode: currency.rawValue, error: error, onCurrencyTap: onCurrencyTap)
    }
}

extension SyncBadge {
    public init(_ status: SyncStatus, showsSynced: Bool = false) {
        let state: State = switch status {
        case .synced: .synced
        case .pending: .pending
        case .rejected: .rejected
        }
        self.init(state: state, showsSynced: showsSynced)
    }
}

extension AppColor {
    /// `color.trip.*` of a trip colour key (same 20 keys as `TripTint`).
    public static func trip(_ key: TripColorKey) -> Color { trip(key.tint) }
    public static func tripContainer(_ key: TripColorKey) -> Color { tripContainer(key.tint) }
    public static func tripGlyph(_ key: TripColorKey) -> Color { tripGlyph(key.tint) }
}

extension TripColorKey {
    var tint: TripTint {
        switch self {
        case .red: .red
        case .orange: .orange
        case .amber: .amber
        case .yellow: .yellow
        case .lime: .lime
        case .green: .green
        case .emerald: .emerald
        case .teal: .teal
        case .cyan: .cyan
        case .sky: .sky
        case .blue: .blue
        case .indigo: .indigo
        case .violet: .violet
        case .purple: .purple
        case .fuchsia: .fuchsia
        case .pink: .pink
        case .rose: .rose
        case .brown: .brown
        case .slate: .slate
        case .graphite: .graphite
        }
    }
}

extension RejectReason {
    /// Short reason under a rejected item (E5).
    public var label: String {
        switch self {
        case .tripLocked: tr("err_reject_reason_trip_locked")
        case .archived: tr("err_reject_reason_archived")
        case .forbidden: tr("err_reject_reason_forbidden")
        case .validation: tr("err_reject_reason_validation")
        case .notMember: tr("err_reject_reason_not_member")
        }
    }
}

extension EnvironmentValues {
    /// SCR-028 shows the Owner "Chuyến đi đã qua ngày kết thúc" prompt above the tabs: the expense tab then hides its
    /// own "Kết thúc hành trình" card (SCR-010 §1.1) until "Để sau".
    public var tripPastEndPromptVisible: Bool {
        get { self[PastEndPromptKey.self] }
        set { self[PastEndPromptKey.self] = newValue }
    }
}

private struct PastEndPromptKey: EnvironmentKey {
    static let defaultValue = false
}
