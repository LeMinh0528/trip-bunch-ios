import CoreModel
import Foundation
import ItineraryDomain
import Presentation

@MainActor
final class ItineraryViewModel: ObservableObject {
    @Published private(set) var state = ItineraryUiState()
    let effects = EffectQueue<ItineraryUiEffect>()

    private let tripId: TripID
    private let initialDay: DayID?
    private let observeItinerary: ObserveItineraryUseCase
    private let connectivity: any Connectivity
    private let addDay: AddTripDayUseCase
    private let movePlace: MovePlaceUseCase
    private var isWriting = false

    init(
        tripId: TripID, initialDay: DayID?, observeItinerary: ObserveItineraryUseCase, connectivity: any Connectivity,
        addDay: AddTripDayUseCase, movePlace: MovePlaceUseCase
    ) {
        self.tripId = tripId
        self.initialDay = initialDay
        self.observeItinerary = observeItinerary
        self.connectivity = connectivity
        self.addDay = addDay
        self.movePlace = movePlace
    }

    /// Called from the View's `.task`; ends when the view disappears.
    func observe() async {
        let stream = combineLatest(
            ItinerarySnapshot.observe(tripId, using: observeItinerary), connectivity.observeIsOnline()
        )
        for await (snapshot, isOnline) in stream {
            state.isOnline = isOnline
            state.snapshot = snapshot
            state.phase = snapshot == nil ? .missing : .content
            if let overview = snapshot?.overview, !overview.days.contains(where: { $0.id == state.selectedDayId }) {
                state.selectedDayId = initialDay.flatMap { id in overview.days.first { $0.id == id }?.id }
                    ?? overview.days.first(where: \.isToday)?.id ?? overview.days.first?.id
            }
            #if DEBUG
            debugAction()
            #endif
        }
    }

    func send(_ intent: ItineraryIntent) {
        switch intent {
        case .selectMode(let mode): state.viewMode = mode
        case .selectDay(let day):
            state.daySheet = nil  // "Xem trên trục giờ" from the day sheet
            state.selectedDayId = day
            state.viewMode = .day
        case .openWishlist: effects.send(.navigate(.wishlist(tripId)))
        case .openMap:
            effects.send(.navigate(.map(tripId, day: state.viewMode == .day ? state.selectedDay?.id : nil)))
        case .openPlace(let place):
            state.overflow = nil
            state.daySheet = nil
            effects.send(.navigate(.place(tripId, place)))
        case .openDayBudget:
            if let day = state.selectedDay?.id { effects.send(.openDayBudget(tripId, day)) }
        case .addItem:
            let toDay = state.permissions?.canEditItinerary == true && state.hasDates
            effects.send(.navigate(.addItem(tripId, dayId: toDay ? state.selectedDay?.id : nil)))
        case .setDate: effects.send(.openTripEdit(tripId))
        case .addDay: appendDay()
        case .tapSlot(let minute):
            if state.permissions?.canEditItinerary == true { state.slotPromptMinute = minute / 5 * 5 }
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
        case .openDaySheet(let day): state.daySheet = day
        case .dismissDaySheet: state.daySheet = nil
        case .addToDay(let day):
            state.addsToDayOnDismiss = day
            state.daySheet = nil
        case .daySheetDismissed:
            guard let day = state.addsToDayOnDismiss else { return }
            state.addsToDayOnDismiss = nil
            effects.send(.navigate(.addItem(tripId, dayId: day)))
        case .requestSetTime(let place):
            state.overflow = nil
            state.daySheet = nil
            state.picker = PlacePicker(placeId: place, kind: .time, currentMinute: findPlace(place)?.startMinute)
        case .requestMoveDay(let place):
            state.overflow = nil
            state.daySheet = nil
            state.picker = PlacePicker(placeId: place, kind: .day, currentMinute: findPlace(place)?.startMinute)
        case .pickTime(let minute?):
            guard let picker = state.picker else { return }
            state.picker = nil
            move(picker.placeId, to: findPlace(picker.placeId)?.dayId ?? state.selectedDay?.id, startMinute: minute)
        case .pickTime(nil):
            guard let picker = state.picker else { return }
            state.picker = nil
            move(picker.placeId, to: findPlace(picker.placeId)?.dayId, startMinute: nil)
        case .pickDay(let day):
            guard let picker = state.picker else { return }
            state.picker = nil
            move(picker.placeId, to: day, startMinute: picker.currentMinute)
        case .clearTime(let place): move(place, to: findPlace(place)?.dayId, startMinute: nil)
        case .dropOnAxis(let place, let minute):
            guard state.permissions?.canEditItinerary == true, let day = findPlace(place)?.dayId else { return }
            move(place, to: day, startMinute: minute)
        case .moveToWishlist(let place): move(place, to: nil, startMinute: findPlace(place)?.startMinute)
        case .dismissPicker: state.picker = nil
        }
    }

    #if DEBUG
    private var debugActionDone = false
    /// Design QA only: `-debugItinerary daySheet` opens "Toàn chuyến" + day 1's sheet; `dayTimeline` then taps
    /// "Xem trên trục giờ" after 2 s (no tap tool on the headless simulator).
    private func debugAction() {
        guard !debugActionDone, let action = UserDefaults.standard.string(forKey: "debugItinerary"),
              let days = state.overview?.days, !days.isEmpty else { return }
        // `-debugItineraryDay N` (1-based) picks another day.
        let day = days[min(max(UserDefaults.standard.integer(forKey: "debugItineraryDay"), 1), days.count) - 1].id
        debugActionDone = true
        send(.selectMode(.trip))
        send(.openDaySheet(day))
        if action == "dayTimeline" {
            Task {
                try? await Task.sleep(nanoseconds: 2_000_000_000)
                send(.selectDay(day))
            }
        }
    }
    #endif

    private func findPlace(_ id: PlaceID) -> Place? { state.snapshot?.places.first { $0.id == id } }

    private func move(_ id: PlaceID, to day: DayID?, startMinute: Int?) {
        guard let trip = state.overview?.trip else { return }
        let useCase = movePlace
        let name = findPlace(id)?.name ?? ""
        perform(what: name) { try await useCase(trip: trip, place: id, to: day, startMinute: startMinute) }
    }

    private func appendDay() {
        guard let trip = state.overview?.trip, state.isOnline, !state.isAddingDay else { return }
        let useCase = addDay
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
