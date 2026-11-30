import CoreModel
import CoreModelUI
import Foundation
import Presentation
import TripDomain

@MainActor
final class TripCalendarViewModel: ObservableObject {
    @Published private(set) var state: TripCalendarUiState
    let effects = EffectQueue<TripCalendarUiEffect>()
    private let trips: any TripRepository

    init(trips: any TripRepository) {
        self.trips = trips
        let today = LocalDate(Date(), in: .current)
        state = TripCalendarUiState(month: CalendarMonth(containing: today), today: today)
    }

    func observe() async {
        for await list in trips.observeTrips() {
            state.trips = list
            state.now = Date()
            state.isLoading = false
            state.loadError = nil
        }
    }

    func send(_ intent: TripCalendarIntent) {
        switch intent {
        case .localeChanged(let firstWeekday): state.firstWeekday = firstWeekday
        case .previousMonth: state.month = state.month.shifted(by: -1)
        case .nextMonth: state.month = state.month.shifted(by: 1)
        case .today:
            state.month = CalendarMonth(containing: state.today)
            state.selectedDate = nil
        case .selectDate(let date): state.selectedDate = state.selectedDate == date ? nil : date
        case .openTrip(let id): effects.send(.openTrip(id))
        case .createTapped: effects.send(.createTrip)
        case .retry: refresh()
        }
    }

    private func refresh() {
        Task {
            do {
                try await trips.refresh()
            } catch {
                if state.trips.isEmpty {
                    state.isLoading = false
                    state.loadError = ErrorText.loadBody(error)
                } else {
                    effects.send(.error(ErrorText.e3(tr("cal_err_refresh"), error: error)))
                }
            }
        }
    }
}
