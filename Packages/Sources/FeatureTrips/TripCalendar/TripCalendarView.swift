import CoreModel
import CoreModelUI
import DesignSystem
import SwiftUI
import TripDomain

/// SCR-027 entry (pushed from Home).
struct TripCalendarView: View {
    @StateObject private var viewModel: TripCalendarViewModel
    let navigation: TripsNavigation
    @State private var snackbar: SnackbarMessage?

    init(viewModel: @autoclosure @escaping () -> TripCalendarViewModel, navigation: TripsNavigation) {
        _viewModel = StateObject(wrappedValue: viewModel())
        self.navigation = navigation
    }

    var body: some View {
        TripCalendarScreen(state: viewModel.state, onIntent: viewModel.send)
            .snackbar($snackbar)
            .task { await viewModel.observe() }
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
                ToolbarItem(placement: .primaryAction) { SmallButton(tr("cal_today")) { onIntent(.today) } }
            }
    }

    @ViewBuilder private var content: some View {
        if state.isLoading {
            LoadingState().frame(maxHeight: .infinity).background(AppColor.background)
        } else if let error = state.loadError {
            ErrorState(title: tr("cal_err_load_title"), message: error) { onIntent(.retry) }
                .frame(maxHeight: .infinity).background(AppColor.background)
        } else {
            ScreenBody {
                Card {
                    MonthGrid(state: state, onIntent: onIntent)
                }
                if let date = state.selectedDate {
                    SectionHeader(tr("cal_selected_day", ["date": DateText.full(date)]))
                    tripRows(state.selectedDayTrips, emptyText: tr("cal_day_empty"))
                } else {
                    SectionHeader(tr("cal_upcoming"))
                    if state.upcoming.isEmpty {
                        EmptyState(illustration: Illustration(Icon.calendar, satellites: [Icon.plane]), title: tr("cal_empty")) {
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
            Text(emptyText).typeStyle(.caption).foregroundStyle(AppColor.onSurfaceMuted)
        }
        ForEach(trips) { trip in
            Button { onIntent(.openTrip(trip.id)) } label: {
                TripCard(icon: trip.icon, color: trip.color, title: trip.title, lines: [TripText.datesAndDestination(trip)]) {
                    Tag(tag(for: trip))
                }
            }
            .buttonStyle(.plain)
        }
    }

    private func tag(for trip: Trip) -> String {
        if trip.phase(now: state.now) == .ongoing { return tr("trl_section_ongoing") }
        if let days = trip.daysUntilStart(now: state.now) { return tr("cal_days_left", ["n": String(days)]) }
        return trip.startDate == nil ? tr("trl_no_date") : TripText.status(trip)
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
