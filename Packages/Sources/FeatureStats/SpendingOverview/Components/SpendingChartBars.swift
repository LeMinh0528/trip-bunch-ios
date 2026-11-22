import CoreModel
import CoreModelUI
import DesignSystem
import ExpenseDomain

/// Bars of the "Đã thanh toán" chart (FR-EXP-29): week → 7 weekdays from the device first weekday,
/// month → one bar per day (axis label every 7 days), year → 12 months.
enum SpendingChartBars {
    static func make(_ overview: SpendingOverview, period: StatsPeriod, range: ClosedRange<LocalDate>,
                     currency: CurrencyCode) -> [BarChart.Bar] {
        let values = Dictionary(
            overview.buckets.filter { $0.currency == currency }.map { ($0.start, $0.myPaid) }, uniquingKeysWith: +
        )
        func label(_ text: String, _ amount: Int64) -> String {
            tr("common_dot_join", ["a": text, "b": MoneyFormat.string(Money(amount, currency))])
        }
        switch period {
        case .week, .month:
            let days = range.lowerBound.days(until: range.upperBound) + 1
            return (0..<days).map { index in
                let day = range.lowerBound.adding(days: index)
                let value = values[day] ?? 0
                let axis = period == .week ? DateText.weekdayShort(day) : (index % 7 == 0 ? DateText.dayMonth(day) : "")
                return BarChart.Bar(id: index, value: value, axisLabel: axis, valueLabel: label(DateText.dayMonth(day), value))
            }
        case .year:
            return (1...12).map { month in
                let start = LocalDate(year: range.lowerBound.year, month: month, day: 1)
                let value = values[start] ?? 0
                let title = tr("spo_range_month", ["month": String(month), "year": String(start.year)])
                return BarChart.Bar(id: month, value: value, axisLabel: tr("spo_axis_month", ["m": String(month)]),
                                    valueLabel: label(title, value))
            }
        }
    }
}
