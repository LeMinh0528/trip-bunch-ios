import CoreModel
import CoreModelUI
import DesignSystem
import SwiftUI

/// SCR-004 "Chọn ngày đi": full-screen range calendar. Months stacked vertically from `earliest`'s month, sticky
/// weekday row, first tap = start, second = end (same day twice = one-day trip), the days between on a light band.
/// Dates are calendar dates of the trip timezone (`today` is computed there by the caller).
struct DateRangeSheet: View {
    let today: LocalDate
    /// Days before this are dimmed and not tappable (today − 2 months, or the saved start when earlier).
    let earliest: LocalDate
    let firstWeekday: Int
    let onDone: (LocalDate?, LocalDate?) -> Void
    let onClose: () -> Void
    @State private var start: LocalDate?
    @State private var end: LocalDate?

    // ponytail: "no limit" forward = 10 years of lazily built months; grow when someone plans further ahead.
    private static let monthsForward = 120

    init(
        start: LocalDate?, end: LocalDate?, today: LocalDate, earliest: LocalDate, firstWeekday: Int,
        onDone: @escaping (LocalDate?, LocalDate?) -> Void, onClose: @escaping () -> Void
    ) {
        _start = State(initialValue: start)
        _end = State(initialValue: end)
        self.today = today
        self.earliest = earliest
        self.firstWeekday = firstWeekday
        self.onDone = onDone
        self.onClose = onClose
    }

    /// Today − 2 months, clamped to the month length (23/11 → 23/09; 31/12 → 31/10; 31/05 → 31/03).
    static func earliestDate(today: LocalDate, savedStart: LocalDate?) -> LocalDate {
        let month = CalendarMonth(containing: today).shifted(by: -2)
        let limit = LocalDate(year: month.year, month: month.month, day: min(today.day, month.lastDay.day))
        guard let savedStart else { return limit }
        return min(limit, savedStart)
    }

    var body: some View {
        SheetScaffold(tr("trf_date_sheet_title"), subtitle: tr("trf_date_sheet_hint"), onClose: onClose) {
            ScrollViewReader { proxy in
                LazyVStack(alignment: .leading, spacing: Spacing.xs) {
                    ForEach(months, id: \.self) { month in
                        monthView(month).id(month)
                    }
                }
                // Next runloop: the lazy rows are not laid out yet in onAppear (it stayed on the earliest month).
                .onAppear { DispatchQueue.main.async { proxy.scrollTo(CalendarMonth(containing: start ?? today), anchor: .top) } }
            }
        } footer: {
            StickyFooter {
                HStack(spacing: Spacing.md) {
                    VStack(alignment: .leading, spacing: 2) {
                        if let start, let end {
                            let days = start.days(until: end) + 1
                            Text(tr("trf_date_sheet_nights", ["days": String(days), "nights": String(days - 1)]))
                                .typeStyle(.titleSmall).foregroundStyle(AppColor.onSurface)
                            Text(tr("trf_date_sheet_itinerary", ["days": String(days)]))
                                .typeStyle(.bodySmall).foregroundStyle(AppColor.onSurfaceVariant)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    // wireframe `.sheetfoot .btn`: regular 40pt button, ≥ 112 wide.
                    PrimaryButton(tr("trf_date_sheet_done")) { onDone(start, end) }
                        .environment(\.buttonSize, .regular)
                        .frame(minWidth: 112)
                        .fixedSize()
                        // Start without end is incomplete; both or none (after "Xoá ngày") can be saved.
                        .disabled(start != nil && end == nil)
                }
            }
        } trailing: {
            TextButton(tr("trf_date_sheet_clear")) {
                start = nil
                end = nil
            }
            .disabled(start == nil)
        } pinned: {
            VStack(spacing: Spacing.sm) {
                summary
                weekdayRow
            }
            .padding(.horizontal, Spacing.lg)
            .padding(.top, Spacing.md)
        }
    }

    private var months: [CalendarMonth] {
        let first = CalendarMonth(containing: earliest)
        return (0..<Self.monthsForward).map { first.shifted(by: $0) }
    }

    /// "Ngày đi → Ngày về" (wireframe `.range-sum`).
    private var summary: some View {
        HStack(spacing: Spacing.sm) {
            summaryCell(tr("trf_date_sheet_start"), start.map(Self.longDate) ?? tr("trf_date_sheet_title"))
            Image(systemName: Icon.arrowRight).foregroundStyle(AppColor.primary).accessibilityHidden(true)
            summaryCell(tr("trf_date_sheet_end"), end.map(Self.longDate) ?? (start == nil ? "" : tr("trf_date_sheet_pick_end")))
        }
        .padding(.vertical, Spacing.md)
        .padding(.horizontal, 14)
        .background(AppColor.secondaryContainer, in: RoundedRectangle(cornerRadius: Radius.lg))
    }

    private func summaryCell(_ label: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(label).typeStyle(.bodySmall).foregroundStyle(AppColor.onSecondaryContainer)
            Text(verbatim: value.isEmpty ? " " : value).typeStyle(.titleSmall).foregroundStyle(AppColor.onSurface).lineLimit(1).minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    /// "T7, 12/12/2026".
    static func longDate(_ date: LocalDate) -> String {
        tr("trf_date_sheet_value", ["weekday": DateText.weekdayShort(date), "date": DateText.full(date)])
    }

    private var weekdayRow: some View {
        VStack(spacing: 0) {
            HStack(spacing: 0) {
                ForEach(CalendarLayout.weekdayStarts(firstWeekday: firstWeekday, month: CalendarMonth(containing: today)), id: \.self) { day in
                    Text(DateText.weekdayShort(day))
                        .typeStyle(.labelMedium)
                        .foregroundStyle(Self.isWeekend(day) ? AppColor.primary : AppColor.onSurfaceVariant)
                        .frame(maxWidth: .infinity)
                }
            }
            .padding(.vertical, 6)
            RowDivider()
        }
        .background(AppColor.surfaceContainerLow)
        .accessibilityHidden(true)
    }

    private func monthView(_ month: CalendarMonth) -> some View {
        let lead = CalendarLayout.weekdayStarts(firstWeekday: firstWeekday, month: month).firstIndex(of: month.firstDay) ?? 0
        let count = month.lastDay.day
        let cells: [LocalDate?] = Array(repeating: nil, count: lead)
            + (1...count).map { LocalDate(year: month.year, month: month.month, day: $0) }
        return VStack(alignment: .leading, spacing: Spacing.xs) {
            Text(tr("trf_date_sheet_month", ["month": String(month.month), "year": String(month.year)]))
                .typeStyle(.titleSmall)
                .foregroundStyle(AppColor.onSurface)
                .padding(.top, 10)
                .padding(.horizontal, Spacing.xs)
                .accessibilityAddTraits(.isHeader)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 0), count: 7), spacing: Spacing.xs) {
                ForEach(Array(cells.enumerated()), id: \.offset) { _, day in
                    if let day { dayCell(day) } else { Color.clear.frame(height: Tokens.Component.RangeCalendar.cell) }
                }
            }
        }
    }

    private func dayCell(_ day: LocalDate) -> some View {
        let isEdge = day == start || day == end
        let isInside = start.map { day > $0 } == true && end.map { day < $0 } == true
        let isDisabled = day < earliest
        let hasRange = start != nil && end != nil && start != end
        return Button { tap(day) } label: {
            Text(String(day.day))
                .typeStyle(.labelLarge)
                .monospacedDigit()
                .foregroundStyle(isEdge ? AppColor.onPrimary : (Self.isWeekend(day) ? AppColor.primary : AppColor.onSurface))
                .frame(maxWidth: .infinity, minHeight: Tokens.Component.RangeCalendar.cell)
                .background {
                    // Band: full cell inside the range, half cell behind the start / end circles.
                    HStack(spacing: 0) {
                        AppColor.secondaryContainer.opacity(isInside || (hasRange && day == end) ? 1 : 0)
                        AppColor.secondaryContainer.opacity(isInside || (hasRange && day == start) ? 1 : 0)
                    }
                }
                .background { if isEdge { Circle().fill(AppColor.primary).frame(width: Tokens.Component.RangeCalendar.disc, height: Tokens.Component.RangeCalendar.disc) } }
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(isDisabled)
        .opacity(isDisabled ? 0.38 : 1)
        .accessibilityLabel(Self.longDate(day))
        .accessibilityAddTraits(isEdge ? .isSelected : [])
    }

    /// Range rules (SCR-004): 1st tap start; 2nd tap end (same day = one-day trip); a day before the start while the
    /// end is open becomes the new start; any tap once both are set starts over.
    private func tap(_ day: LocalDate) {
        if let current = start, end == nil, day >= current {
            end = day
        } else {
            start = day
            end = nil
        }
    }

    private static func isWeekend(_ day: LocalDate) -> Bool {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC") ?? .current
        let weekday = calendar.component(.weekday, from: day.startOfDay(in: calendar.timeZone))
        return weekday == 1 || weekday == 7
    }
}

#Preview("Date range") {
    let today = LocalDate(year: 2026, month: 11, day: 23)
    return DateRangeSheet(
        start: LocalDate(year: 2026, month: 12, day: 12), end: LocalDate(year: 2026, month: 12, day: 14), today: today,
        earliest: DateRangeSheet.earliestDate(today: today, savedStart: nil), firstWeekday: 2, onDone: { _, _ in }, onClose: {}
    )
}
