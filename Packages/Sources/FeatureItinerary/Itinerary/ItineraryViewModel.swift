import CoreModel
import DesignSystem
import Foundation
import ItineraryDomain

@MainActor
final class ItineraryViewModel: ObservableObject {
    @Published private(set) var state = ItineraryUiState()
    let effects = EffectQueue<ItineraryUiEffect>()

    private let tripId: TripID
    private let initialDay: DayID?
    private let dependencies: ItineraryDependencies
    private var isWriting = false

    init(tripId: TripID, initialDay: DayID?, dependencies: ItineraryDependencies) {
        self.tripId = tripId
        self.initialDay = initialDay
        self.dependencies = dependencies
    }

    /// Called from the View's `.task`; ends when the view disappears.
    func observe() async {
        let stream = combineLatest(
            ItinerarySnapshot.observe(tripId, dependencies: dependencies), dependencies.connectivity.observeIsOnline()
        )
        for await (snapshot, isOnline) in stream {
            state.isOnline = isOnline
            state.snapshot = snapshot
            state.phase = snapshot == nil ? .missing : .content
            if let overview = snapshot?.overview, !overview.days.contains(where: { $0.id == state.selectedDayId }) {
                state.selectedDayId = initialDay.flatMap { id in overview.days.first { $0.id == id }?.id }
                    ?? overview.days.first(where: \.isToday)?.id ?? overview.days.first?.id
            }
        }
    }

    func send(_ intent: ItineraryIntent) {
        switch intent {
        case .selectMode(let mode): state.viewMode = mode
        case .selectDay(let day):
            state.selectedDayId = day
            state.viewMode = .day
        case .openWishlist: effects.send(.navigate(.wishlist(tripId)))
        case .openPlace(let place):
            state.overflow = nil
            effects.send(.navigate(.place(tripId, place)))
        case .openDayBudget:
            if let day = state.selectedDay?.id { effects.send(.openDayBudget(tripId, day)) }
        case .addItem:
            let toDay = state.permissions?.canEditItinerary == true && state.hasDates
            effects.send(.navigate(.addItem(tripId, dayId: toDay ? state.selectedDay?.id : nil)))
        case .setDate: effects.send(.openTripEdit(tripId))
        case .addDay: addDay()
        case .tapSlot(let minute):
            if state.permissions?.canEditItinerary == true { state.slotPromptMinute = minute / 15 * 15 }
        case .slotAddNew:
            if let minute = state.slotPromptMinute, let day = state.selectedDay?.id {
                effects.send(.navigate(.addItem(tripId, dayId: day, startMinute: minute)))
            }
            state.slotPromptMinute = nil
        case .slotFromWishlist:
            if let minute = state.slotPromptMinute, let day = state.selectedDay?.id {
                effects.send(.navigate(.wishlist(tripId, targetDay: day, targetStartMinute: minute)))
            }
            state.slotPromptMinute = nil
        case .dismissSlot: state.slotPromptMinute = nil
        case .openOverflow(let overflow):
            state.overflow = OverflowSelection(overflow: overflow, dayIndex: state.selectedDay?.day.index ?? 1)
        case .dismissOverflow: state.overflow = nil
        case .requestSetTime(let place):
            state.overflow = nil
            state.picker = PlacePicker(placeId: place, kind: .time, currentMinute: findPlace(place)?.startMinute)
        case .requestMoveDay(let place):
            state.overflow = nil
            state.picker = PlacePicker(placeId: place, kind: .day, currentMinute: findPlace(place)?.startMinute)
        case .pickTime(let minute):
            guard let picker = state.picker else { return }
            state.picker = nil
            move(picker.placeId, to: findPlace(picker.placeId)?.dayId ?? state.selectedDay?.id, startMinute: minute)
        case .pickDay(let day):
            guard let picker = state.picker else { return }
            state.picker = nil
            move(picker.placeId, to: day, startMinute: picker.currentMinute)
        case .clearTime(let place): move(place, to: findPlace(place)?.dayId, startMinute: nil)
        case .moveToWishlist(let place): move(place, to: nil, startMinute: nil)
        case .dismissPicker: state.picker = nil
        }
    }

    private func findPlace(_ id: PlaceID) -> Place? { state.snapshot?.places.first { $0.id == id } }

    private func move(_ id: PlaceID, to day: DayID?, startMinute: Int?) {
        guard let trip = state.overview?.trip else { return }
        let useCase = dependencies.movePlace
        let name = findPlace(id)?.name ?? ""
        perform(what: name) { try await useCase(trip: trip, place: id, to: day, startMinute: startMinute) }
    }

    private func addDay() {
        guard let trip = state.overview?.trip, state.isOnline, !state.isAddingDay else { return }
        let useCase = dependencies.addDay
        state.isAddingDay = true
        perform(what: tr("iti_err_day_add")) { try await useCase(trip: trip) }
    }

    /// One write at a time (no double submit); failures become an E3 snackbar.
    private func perform(what: String, _ work: @escaping @Sendable () async throws -> Void) {
        guard !isWriting else { return }
        isWriting = true
        Task {
            defer {
                isWriting = false
                state.isAddingDay = false
            }
            do {
                try await work()
            } catch {
                effects.send(.snackbar(ItineraryText.writeError(error, what: what)))
            }
        }
    }
}
