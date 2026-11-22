import CoreModel
import CoreModelUI
import DesignSystem
import SwiftUI

/// Month header (‹ month ›) + weekday titles + week rows with trip bands in ≤ 3 lanes and "+n".
struct MonthGrid: View {
    let state: TripCalendarUiState
    let onIntent: (TripCalendarIntent) -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let laneHeight: CGFloat = 16

    var body: some View {
        VStack(spacing: Spacing.sm) {
            HStack {
                TopBarIconButton(Icon.chevronLeft, accessibilityLabel: tr("cal_prev_month")) { onIntent(.previousMonth) }
                Spacer()
                Text(tr("cal_month", ["month": String(state.month.month), "year": String(state.month.year)]))
                    .typeStyle(.bodyStrong)
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                TopBarIconButton(Icon.chevronRight, accessibilityLabel: tr("cal_next_month")) { onIntent(.nextMonth) }
            }
            HStack(spacing: 0) {
                ForEach(CalendarLayout.weekdayStarts(firstWeekday: state.firstWeekday, month: state.month), id: \.self) { day in
                    Text(DateText.weekdayShort(day)).typeStyle(.micro).foregroundStyle(AppColor.onSurfaceMuted)
                        .frame(maxWidth: .infinity)
                }
            }
            ForEach(state.weeks) { week in weekRow(week) }
        }
        .gesture(DragGesture(minimumDistance: 30).onEnded { value in
            if value.translation.width < -50 { onIntent(.nextMonth) } else if value.translation.width > 50 { onIntent(.previousMonth) }
        })
        .animation(reduceMotion ? nil : .easeOut(duration: Motion.short), value: state.month)
    }

    private func weekRow(_ week: CalendarWeek) -> some View {
        VStack(spacing: 2) {
            HStack(spacing: 0) {
                ForEach(Array(week.days.enumerated()), id: \.element) { column, day in
                    dayCell(day, week: week, column: column)
                }
            }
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
                            .typeStyle(.micro).foregroundStyle(AppColor.onSurfaceMuted)
                            .frame(width: width)
                            .offset(x: width * CGFloat(column), y: CGFloat(CalendarLayout.maxLanes) * Self.laneHeight)
                    }
                }
            }
            .frame(height: Self.laneHeight * CGFloat(CalendarLayout.maxLanes + (week.overflow.isEmpty ? 0 : 1)))
            .accessibilityHidden(true)
        }
    }

    private func band(_ segment: CalendarSegment) -> some View {
        let fill = segment.isPast ? AppColor.outline : AppColor.trip(segment.trip.color)
        return HStack(spacing: 2) {
            if segment.showsLabel {
                Image(systemName: segment.trip.icon.symbol).imageScale(.small)
                Text(segment.trip.title).lineLimit(1)
            }
            Spacer(minLength: 0)
        }
        .font(.system(size: 10, weight: .semibold))
        .foregroundStyle(segment.isPast ? AppColor.onSurfaceMuted : Color.white)
        .padding(.horizontal, 4)
        .background(fill, in: RoundedRectangle(cornerRadius: 4))
    }

    private func dayCell(_ day: LocalDate, week: CalendarWeek, column: Int) -> some View {
        let isToday = day == state.today
        let isSelected = day == state.selectedDate
        let inMonth = state.month.contains(day)
        let names = week.segments.filter { $0.startColumn <= column && column <= $0.endColumn }.map(\.trip.title)
        return Button { onIntent(.selectDate(day)) } label: {
            Text(String(day.day))
                .typeStyle(isToday ? .label : .caption)
                .foregroundStyle(isToday ? AppColor.onPrimary : (inMonth ? AppColor.onSurface : AppColor.onSurfaceMuted.opacity(0.6)))
                .frame(width: 28, height: 28)
                .background { if isToday { Circle().fill(AppColor.primary) } }
                .overlay { if isSelected && !isToday { Circle().stroke(AppColor.primary, lineWidth: 1.5) } }
                .frame(maxWidth: .infinity, minHeight: TouchTarget.minimum)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(ListFormatter.localizedString(byJoining: [DateText.full(day)] + names))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}
