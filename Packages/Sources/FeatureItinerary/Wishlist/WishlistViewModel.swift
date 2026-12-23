import CoreModel
import Foundation
import ItineraryDomain
import Presentation

@MainActor
final class WishlistViewModel: ObservableObject {
    @Published private(set) var state = WishlistUiState()
    let effects = EffectQueue<WishlistUiEffect>()

    private let tripId: TripID
    private let observeItinerary: ObserveItineraryUseCase
    private let movePlace: MovePlaceUseCase
    private let scheduleWishlist: ScheduleWishlistItemsUseCase
    private let toggleVote: TogglePlaceVoteUseCase

    init(
        tripId: TripID, target: WishlistTarget?, observeItinerary: ObserveItineraryUseCase,
        movePlace: MovePlaceUseCase, scheduleWishlist: ScheduleWishlistItemsUseCase,
        toggleVote: TogglePlaceVoteUseCase
    ) {
        self.tripId = tripId
        self.observeItinerary = observeItinerary
        self.movePlace = movePlace
        self.scheduleWishlist = scheduleWishlist
        self.toggleVote = toggleVote
        state.target = target
        state.isSelecting = target != nil
    }

    func observe() async {
        for await snapshot in ItinerarySnapshot.observe(tripId, using: observeItinerary) {
            state.snapshot = snapshot
            state.phase = snapshot == nil ? .missing : .content
            let pending = Set(state.allPending.map(\.id))
            state.selected.removeAll { !pending.contains($0) }
        }
    }

    func send(_ intent: WishlistIntent) {
        switch intent {
        case .startSelection: state.isSelecting = true
        case .exitSelection:
            if state.target != nil { effects.send(.close) }
            state.isSelecting = false
            state.selected = []
        case .toggleSelect(let id):
            if let index = state.selected.firstIndex(of: id) {
                state.selected.remove(at: index)
            } else {
                // From a timeline slot exactly one item is chosen.
                state.selected = state.target == nil ? state.selected + [id] : [id]
            }
        case .openPlace(let id): effects.send(.navigate(.place(tripId, id)))
        case .add: effects.send(.navigate(.addItem(tripId, dayId: nil)))
        case .openSort: state.isSortSheetOpen = true
        case .setSort(let sort):
            state.sort = sort
            state.isSortSheetOpen = false
        case .closeSort: state.isSortSheetOpen = false
        case .toggleMine: state.mineOnly.toggle()
        case .openCategory: state.isCategorySheetOpen = true
        case .setCategory(let category):
            state.category = category
            state.isCategorySheetOpen = false
        case .closeCategory: state.isCategorySheetOpen = false
        case .toggleVote(let id): vote(id)
        case .openVoters(let id): state.votersPlaceId = id
        case .closeVoters: state.votersPlaceId = nil
        case .toggleScheduled: state.isScheduledExpanded.toggle()
        case .confirmSelection: confirm()
        case .pickDay(let day):
            state.isDayPickerOpen = false
            schedule(to: day)
        case .closeDayPicker: state.isDayPickerOpen = false
        case .setDates:
            state.opensTripEditOnDismiss = true
            state.isDayPickerOpen = false
        case .dayPickerDismissed:
            guard state.opensTripEditOnDismiss else { return }
            state.opensTripEditOnDismiss = false
            effects.send(.openTripEdit(tripId))
        case .tripEditClosed: if !state.selected.isEmpty { state.isDayPickerOpen = true }
        }
    }

    private func vote(_ id: PlaceID) {
        guard let trip = state.snapshot?.trip, let me = state.me,
              let place = state.allPending.first(where: { $0.id == id }) else { return }
        let useCase = toggleVote
        perform(what: place.name) { try await useCase(trip: trip, place: place, me: me) }
    }

    private func confirm() {
        guard !state.selected.isEmpty else { return }
        guard let target = state.target, let trip = state.snapshot?.trip, let place = state.selected.first else {
            state.isDayPickerOpen = true
            return
        }
        // Slot mode: one item straight into the tapped day / time, then back to SCR-005.
        let useCase = movePlace
        perform(what: "", onSuccess: { [weak self] in self?.effects.send(.close) }) {
            try await useCase(trip: trip, place: place, to: target.dayId, startMinute: target.startMinute)
        }
    }

    private func schedule(to day: DayID) {
        guard let trip = state.snapshot?.trip, let dayIndex = state.snapshot?.day(day)?.index else { return }
        let ids = state.selected
        let useCase = scheduleWishlist
        let text = tr("wsh_moved_snackbar", ["n": String(ids.count), "k": String(dayIndex)])
        perform(what: "", onSuccess: { [weak self] in
            guard let self else { return }
            state.isSelecting = false
            state.selected = []
            effects.send(.moved(text, tripId, day))
        }) {
            try await useCase(trip: trip, places: ids, to: day)
        }
    }

    private func perform(
        what: String, onSuccess: (@MainActor () -> Void)? = nil, _ work: @escaping @Sendable () async throws -> Void
    ) {
        guard !state.isWriting else { return }
        state.isWriting = true
        Task {
            defer { state.isWriting = false }
            do {
                try await work()
                onSuccess?()
            } catch {
                effects.send(.snackbar(ItineraryText.writeError(error, what: what)))
            }
        }
    }
}
