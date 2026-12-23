import CoreModel
import CoreModelUI
import DesignSystem
import SwiftUI
import TripDomain

/// SCR-027 entry (pushed from Home).
struct TripCalendarView: View {
    @StateObject private var viewModel: TripCalendarViewModel
    @Environment(\.calendar) private var calendar
    let navigation: TripsNavigation
    @State private var snackbar: SnackbarMessage?

    init(viewModel: @autoclosure @escaping () -> TripCalendarViewModel, navigation: TripsNavigation) {
        _viewModel = StateObject(wrappedValue: viewModel())
        self.navigation = navigation
    }

    var body: some View {
        TripCalendarScreen(state: viewModel.state, onIntent: viewModel.send)
            .snackbar($snackbar)
            .task {
                viewModel.send(.localeChanged(firstWeekday: calendar.firstWeekday))
                await viewModel.observe()
            }
            .onChange(of: calendar.firstWeekday) { viewModel.send(.localeChanged(firstWeekday: $0)) }
            .task {
                for await effect in viewModel.effects.stream() {
                    switch effect {
                    case .openTrip(let id): navigation.openTrip(id)
                    case .createTrip: navigation.openCreateTrip()
                    case .error(let text): snackbar = SnackbarMessage(text, style: .error)
                    }
                }
            }
    }
}

struct TripCalendarScreen: View {
    let state: TripCalendarUiState
    let onIntent: (TripCalendarIntent) -> Void

    var body: some View {
        content
            .topBar(tr("cal_title"))
            .toolbar {
                ToolbarItem(placement: .primaryAction) { SmallButton(tr("date_today")) { onIntent(.today) } }
            }
    }

    @ViewBuilder private var content: some View {
        if state.isLoading {
            LoadingState().frame(maxHeight: .infinity).contentTray()
        } else if let error = state.loadError {
            ErrorState(title: tr("cal_err_load_title"), message: error) { onIntent(.retry) }
                .frame(maxHeight: .infinity).contentTray()
        } else {
            ScreenBody {
                Card(padding: Spacing.xs) {
                    MonthGrid(state: state, onIntent: onIntent)
                }
                if let date = state.selectedDate {
                    SectionHeader(tr("cal_selected_day", ["date": DateText.full(date)]))
                    tripRows(state.selectedDayTrips, emptyText: tr("cal_day_empty"))
                } else {
                    SectionHeader(tr("cal_upcoming"))
                    if state.upcoming.isEmpty {
                        EmptyState(illustration: Illustration(.emptyItinerary), title: tr("cal_empty")) {
                            PrimaryButton(tr("trl_create_trip"), icon: Icon.add) { onIntent(.createTapped) }
                        }
                    } else {
                        tripRows(state.upcoming, emptyText: nil)
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func tripRows(_ trips: [Trip], emptyText: String?) -> some View {
        if trips.isEmpty, let emptyText {
            Text(emptyText).typeStyle(.bodyMedium).foregroundStyle(AppColor.onSurfaceVariant).padding(.horizontal, Spacing.xs)
        }
        ForEach(trips) { trip in
            Button { onIntent(.openTrip(trip.id)) } label: {
                TripCard(icon: trip.icon, color: trip.color, title: trip.title, status: tag(for: trip), meta: [TripText.datesMeta(trip)])
            }
            .buttonStyle(.plain)
        }
    }

    private func tag(for trip: Trip) -> TripStatusChip {
        if trip.phase(now: state.now) == .ongoing { return TripStatusChip(tr("trl_section_ongoing"), kind: .go) }
        if let days = trip.daysUntilStart(now: state.now) { return TripStatusChip(tr("cal_days_left", ["n": String(days)]), kind: .up) }
        return trip.startDate == nil ? TripStatusChip(tr("trl_no_date"), kind: .up) : TripText.statusChip(trip)
    }
}

#Preview("Content") {
    NavigationStack { TripCalendarScreen(state: TripCalendarPreviewData.content, onIntent: { _ in }) }
}

#Preview("Day selected") {
    NavigationStack { TripCalendarScreen(state: TripCalendarPreviewData.daySelected, onIntent: { _ in }) }
}

#Preview("Empty") {
    NavigationStack { TripCalendarScreen(state: TripCalendarPreviewData.empty, onIntent: { _ in }) }
}

#Preview("Loading") {
    NavigationStack { TripCalendarScreen(state: TripCalendarPreviewData.loading, onIntent: { _ in }) }
}
