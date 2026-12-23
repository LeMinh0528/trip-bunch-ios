import CoreModel
import CoreModelUI
import DesignSystem
import SwiftUI

/// Month header (‹ month ›) + weekday titles + week rows with trip bands in ≤ 3 lanes and "+n".
struct MonthGrid: View {
    let state: TripCalendarUiState
    let onIntent: (TripCalendarIntent) -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize

    private static let laneHeight: CGFloat = 16

    var body: some View {
        VStack(spacing: Spacing.sm) {
            HStack {
                monthButton(Icon.chevronLeft, label: tr("cal_prev_month")) { onIntent(.previousMonth) }
                Spacer()
                Text(tr("cal_month", ["month": String(state.month.month), "year": String(state.month.year)]))
                    .typeStyle(.titleMonth)
                    .foregroundStyle(AppColor.onSurface)
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                monthButton(Icon.chevronRight, label: tr("cal_next_month")) { onIntent(.nextMonth) }
            }
            .padding(Spacing.sm)
            HStack(spacing: 0) {
                ForEach(CalendarLayout.weekdayStarts(firstWeekday: state.firstWeekday, month: state.month), id: \.self) { day in
                    // Weekend titles in primary (wireframe 02 · SCR-027).
                    Text(DateText.weekdayShort(day)).typeStyle(.labelSmall)
                        .foregroundStyle(isWeekend(day) ? AppColor.primary : AppColor.onSurfaceVariant)
                        .frame(maxWidth: .infinity)
                }
            }
            VStack(spacing: 0) { ForEach(state.weeks) { week in weekRow(week) } }
        }
        .gesture(DragGesture(minimumDistance: 30).onEnded { value in
            if value.translation.width < -50 { onIntent(.nextMonth) } else if value.translation.width > 50 { onIntent(.previousMonth) }
        })
        // Month change medium2 emphasized; Reduce Motion: no slide.
        .animation(reduceMotion ? nil : Motion.enter(reduceMotion: false, duration: Motion.medium2), value: state.month)
    }

    /// wireframe SCR-027: 40pt tonal round buttons either side of the month (44pt touch area).
    private func monthButton(_ icon: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon).font(.system(size: ComponentSize.iconChip, weight: .semibold))
                .foregroundStyle(AppColor.onSecondaryContainer)
                .frame(width: 40, height: 40)
                .background(AppColor.secondaryContainer, in: Circle())
                .frame(width: TouchTarget.minimum, height: TouchTarget.minimum)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }

    private func isWeekend(_ day: LocalDate) -> Bool {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        let weekday = calendar.component(.weekday, from: day.startOfDay(in: .gmt))
        return weekday == 1 || weekday == 7
    }

    /// wireframe `.mcal .wk`: 4/6 padding, 24pt day number, 3pt gap, used lanes only, ≥ 58pt. The whole column
    /// (number + bands) is the day's touch target so the compact row keeps ≥ 44pt targets.
    private func weekRow(_ week: CalendarWeek) -> some View {
        let lanes = (week.segments.map(\.lane).max().map { $0 + 1 } ?? 0) + (week.overflow.isEmpty ? 0 : 1)
        return VStack(spacing: 0) {
            RowDivider()
            VStack(spacing: 3) {
                HStack(spacing: 0) {
                    ForEach(week.days, id: \.self) { day in dayNumber(day) }
                }
                // 200 % text: no room for labelled bands, only a colour dot under the number (SCR-027).
                if typeSize.isAccessibilitySize {
                    HStack(spacing: 0) {
                        ForEach(0..<7, id: \.self) { column in
                            dot(week.segments.first { $0.startColumn <= column && column <= $0.endColumn })
                        }
                    }
                    .accessibilityHidden(true)
                } else {
                    bands(week, lanes: lanes)
                }
            }
            .padding(.top, Spacing.xs)
            .padding(.bottom, 6)
            .frame(minHeight: 58, alignment: .top)
            .overlay {
                HStack(spacing: 0) {
                    ForEach(Array(week.days.enumerated()), id: \.element) { column, day in
                        dayButton(day, week: week, column: column)
                    }
                }
            }
        }
    }

    private func dot(_ segment: CalendarSegment?) -> some View {
        Circle()
            .fill(segment.map { $0.isPast ? AppColor.onSurfaceVariant : AppColor.tripGlyph($0.trip.color) } ?? .clear)
            .frame(width: 6, height: 6)
            .frame(maxWidth: .infinity)
    }

    private func bands(_ week: CalendarWeek, lanes: Int) -> some View {
        GeometryReader { proxy in
            let width = proxy.size.width / 7
            ZStack(alignment: .topLeading) {
                ForEach(week.segments) { segment in
                    band(segment)
                        .frame(width: width * CGFloat(segment.endColumn - segment.startColumn + 1) - 2, height: Self.laneHeight - 2)
                        .offset(x: width * CGFloat(segment.startColumn) + 1, y: CGFloat(segment.lane) * Self.laneHeight)
                }
                ForEach(week.overflow.keys.sorted(), id: \.self) { column in
                    Text(tr("cal_more", ["n": String(week.overflow[column] ?? 0)]))
                        .typeStyle(.labelSmall).foregroundStyle(AppColor.onSurfaceVariant)
                        .frame(width: width)
                        .offset(x: width * CGFloat(column), y: CGFloat(CalendarLayout.maxLanes) * Self.laneHeight)
                }
            }
        }
        .frame(height: Self.laneHeight * CGFloat(lanes))
        .accessibilityHidden(true)
    }

    private func dayNumber(_ day: LocalDate) -> some View {
        let isToday = day == state.today
        let isSelected = day == state.selectedDate
        return Text(String(day.day))
            .typeStyle(.labelMedium)
            .foregroundStyle(isToday ? AppColor.onPrimary : (state.month.contains(day) ? AppColor.onSurface : AppColor.onSurfaceVariant))
            .frame(width: Tokens.Component.MonthCalendar.day, height: Tokens.Component.MonthCalendar.day)
            .background { if isToday { Circle().fill(AppColor.primary) } }
            .overlay { if isSelected && !isToday { Circle().strokeBorder(AppColor.primary, lineWidth: 2) } }
            .frame(maxWidth: .infinity)
    }

    /// Light trip tint with the trip colour as text; past trips muted (wireframe `.mcal .ev`).
    private func band(_ segment: CalendarSegment) -> some View {
        let fill = segment.isPast ? AppColor.surfaceContainer : AppColor.tripContainer(segment.trip.color)
        return HStack(spacing: 2) {
            if segment.showsLabel {
                Image(systemName: segment.trip.icon.symbol).font(.system(size: Tokens.TripIcon.Sizes.CalendarBar.glyph))
                Text(segment.trip.title).lineLimit(1)
            }
            Spacer(minLength: 0)
        }
        // Continuation pieces have no label: fill the frame so the band still shows.
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .typeStyle(.labelSmall)
        .foregroundStyle(segment.isPast ? AppColor.onSurfaceVariant : AppColor.tripGlyph(segment.trip.color))
        .padding(.horizontal, 4)
        .background(fill, in: RoundedRectangle(cornerRadius: Radius.extraSmall))
    }

    private func dayButton(_ day: LocalDate, week: CalendarWeek, column: Int) -> some View {
        let names = week.tripTitles(at: column)
        return Button { onIntent(.selectDate(day)) } label: {
            Color.clear.frame(maxWidth: .infinity, maxHeight: .infinity).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(ListFormatter.localizedString(byJoining: [DateText.full(day)] + names))
        .accessibilityAddTraits(day == state.selectedDate ? .isSelected : [])
    }
}
