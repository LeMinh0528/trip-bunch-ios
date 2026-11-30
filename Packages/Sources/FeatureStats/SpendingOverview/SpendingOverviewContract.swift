import CoreModel
import CoreModelUI
import DesignSystem
import ExpenseDomain
import Foundation

struct SpendingOverviewUiState: Equatable {
    var period: StatsPeriod = .month
    var anchor = LocalDate(Date(), in: .current)
    var today = LocalDate(Date(), in: .current)
    /// Device first weekday (1 = Sunday … 7 = Saturday), sent by the view (`localeChanged`); Monday until then.
    var weekStartsOn = 2
    var overview: SpendingOverview?
    var isLoading = true
    var loadError: AppError.Code?
    /// Showing the cached copy while offline ("Cập nhật lúc …").
    var isStale = false
    var isOnline = true
    var selectedCurrency: CurrencyCode?

    var range: ClosedRange<LocalDate> {
        GetMySpendingUseCase.range(period: period, anchor: anchor, weekStartsOn: weekStartsOn)
    }

    var canGoNext: Bool { range.upperBound < today }

    var rangeLabel: String {
        switch period {
        case .week: tr("spo_range_week", ["start": DateText.dayMonth(range.lowerBound), "end": DateText.full(range.upperBound)])
        case .month: tr("spo_range_month", ["month": String(anchor.month), "year": String(anchor.year)])
        case .year: tr("spo_range_year", ["year": String(anchor.year)])
        }
    }

    /// The period inside a sentence ("tuần này", "tháng 10/2026") for empty / error copy.
    var periodPhrase: String {
        let isCurrent = range.contains(today)
        switch period {
        case .week:
            return isCurrent ? tr("spo_period_this_week")
                : tr("spo_period_in_week", ["start": DateText.dayMonth(range.lowerBound), "end": DateText.full(range.upperBound)])
        case .month:
            return isCurrent ? tr("spo_period_this_month")
                : tr("spo_period_in_month", ["month": String(anchor.month), "year": String(anchor.year)])
        case .year:
            return isCurrent ? tr("spo_period_this_year") : tr("spo_period_in_year", ["year": String(anchor.year)])
        }
    }

    var currencies: [CurrencyCode] { overview?.totals.map(\.currency) ?? [] }

    /// Selected, else the currency with the largest amount (SCR-026 §1.1).
    var currency: CurrencyCode? {
        selectedCurrency ?? overview?.totals.max { $0.myPaid < $1.myPaid }?.currency
    }

    /// Totals of the shown currency; a zero card when the period has no data (cards stay, SCR-026 empty).
    /// ponytail: the zero card is in VND; use the profile default currency once the use case exposes it.
    var totals: SpendingOverview.CurrencyTotals {
        overview?.totals.first { $0.currency == currency }
            ?? .init(currency: currency ?? .vnd, tripCount: 0, myPaid: 0, myShare: 0, tripTotal: 0)
    }

    /// "Theo danh mục" in the shown currency.
    var categories: SpendingOverview.CategoryBreakdown? { overview?.categories(in: totals.currency) }

    /// Bars of the "Đã thanh toán" chart in the shown currency.
    var bars: [BarChart.Bar] {
        overview.map { SpendingChartBars.make($0, period: period, range: range, currency: totals.currency) } ?? []
    }
}

enum SpendingOverviewIntent: Sendable {
    case localeChanged(firstWeekday: Int)
    case selectPeriod(StatsPeriod)
    case previous
    case next
    case backToCurrent
    case selectCurrency(CurrencyCode)
    case retry
    case openTrip(TripID)
}

enum SpendingOverviewUiEffect: Sendable {
    case snackbar(String)
    case openTrip(TripID)
}
