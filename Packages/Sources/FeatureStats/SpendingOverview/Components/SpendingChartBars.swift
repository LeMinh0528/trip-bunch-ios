import CoreModel
import CoreModelUI
import DesignSystem
import ExpenseDomain

/// Bars of the "Đã thanh toán" chart (FR-EXP-29): week → 7 weekdays from the device first weekday (axis T2…CN),
/// month → one bar per day (axis 1 / 5 / 10 / 15 / 20 / 25 / 30 under their day), year → 12 months (axis 1…12).
enum SpendingChartBars {
    private static let monthAxisDays: Set<Int> = [1, 5, 10, 15, 20, 25, 30]

    static func make(_ overview: SpendingOverview, period: StatsPeriod, range: ClosedRange<LocalDate>,
                     currency: CurrencyCode) -> [BarChart.Bar] {
        let values = Dictionary(
            overview.buckets.filter { $0.currency == currency }.map { ($0.start, $0.myPaid) }, uniquingKeysWith: +
        )
        func amount(_ value: Int64) -> String { MoneyFormat.string(Money(value, currency)) }
        switch period {
        case .week, .month:
            let days = range.lowerBound.days(until: range.upperBound) + 1
            return (0..<days).map { index in
                let day = range.lowerBound.adding(days: index)
                let value = values[day] ?? 0
                if period == .week {
                    return BarChart.Bar(
                        id: index, value: value, axisLabel: DateText.weekdayShort(day),
                        valueLabel: tr("spo_bar_label_weekday", [
                            "weekday": DateText.weekdayShort(day), "date": DateText.dayMonth(day), "amount": amount(value),
                        ])
                    )
                }
                return BarChart.Bar(
                    id: index, value: value, axisLabel: monthAxisDays.contains(day.day) ? String(day.day) : "",
                    valueLabel: tr("spo_bar_label_day", ["date": DateText.dayMonth(day), "amount": amount(value)])
                )
            }
        case .year:
            return (1...12).map { month in
                let start = LocalDate(year: range.lowerBound.year, month: month, day: 1)
                let value = values[start] ?? 0
                return BarChart.Bar(
                    id: month, value: value, axisLabel: String(month),
                    valueLabel: tr("spo_bar_label_month", ["month": String(month), "year": String(start.year), "amount": amount(value)])
                )
            }
        }
    }
}
