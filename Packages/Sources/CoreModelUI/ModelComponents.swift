import CoreModel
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
    public init(_ money: Money, sign: MoneyFormat.Sign = .none, style: TypeStyle = .body) {
        self.init(MoneyFormat.string(money, sign: sign), tone: MoneyTone(money, sign: sign), style: style)
    }
}

extension BalanceCard {
    public init(
        caption: String, balance: Money, @ViewBuilder leading: () -> Leading = { EmptyView() },
        action: (() -> Void)? = nil
    ) {
        self.init(
            caption: caption, amount: MoneyFormat.string(balance, sign: .always), tone: MoneyTone(balance, sign: .always),
            leading: leading, action: action
        )
    }
}

extension KeyValueRow where Value == MoneyText {
    /// Convenience for money values.
    public init(_ label: String, money: Money, sign: MoneyFormat.Sign = .none, isEmphasized: Bool = false) {
        self.init(label, isEmphasized: isEmphasized) {
            MoneyText(money, sign: sign, style: isEmphasized ? .bodyStrong : .body)
        }
    }
}

extension ExpenseRow {
    public init(
        category: ExpenseCategory?, isTransfer: Bool, title: String, amount: Money, meta: String, myDelta: String? = nil,
        isRejected: Bool = false, @ViewBuilder tags: () -> Tags = { EmptyView() }
    ) {
        self.init(
            symbol: (category ?? .other).symbol, isTransfer: isTransfer, title: title, amount: MoneyFormat.string(amount),
            meta: meta, myDelta: myDelta, isRejected: isRejected, tags: tags
        )
    }
}

extension CategoryThumb {
    public init(_ category: ExpenseCategory) { self.init(symbol: category.symbol) }
}

extension TripIconBadge {
    public init(icon: TripIconKey, color: TripColorKey, size: Size = .medium) {
        self.init(symbol: icon.symbol, tint: AppColor.trip(color), size: size)
    }
}

extension TripCard {
    public init(
        icon: TripIconKey, color: TripColorKey, title: String, lines: [String],
        @ViewBuilder accessory: () -> Accessory = { EmptyView() }
    ) {
        self.init(symbol: icon.symbol, tint: AppColor.trip(color), title: title, lines: lines, accessory: accessory)
    }
}

extension QrCodeScreen {
    public init(url: URL, tripTitle: String, icon: TripIconKey, color: TripColorKey, dates: String?, onClose: @escaping () -> Void) {
        self.init(url: url, tripTitle: tripTitle, symbol: icon.symbol, tint: AppColor.trip(color), dates: dates, onClose: onClose)
    }
}

extension AmountField {
    public init(
        _ label: String?, text: Binding<String>, currency: CurrencyCode, error: String? = nil,
        onCurrencyTap: (() -> Void)? = nil
    ) {
        self.init(label, text: text, currencyCode: currency.rawValue, error: error, onCurrencyTap: onCurrencyTap)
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
