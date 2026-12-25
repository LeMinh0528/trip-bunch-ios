import CoreModel
import CoreModelUI
import Foundation
import ItineraryDomain
import Presentation

@MainActor
final class PlaceFormViewModel: ObservableObject {
    @Published private(set) var state: PlaceFormUiState
    let effects = EffectQueue<PlaceFormUiEffect>()

    private let tripId: TripID
    private let observeItinerary: ObserveItineraryUseCase
    private let savePlace: SavePlaceUseCase
    private let deletePlace: DeletePlaceUseCase
    private var geocodeTask: Task<Void, Never>?

    init(
        tripId: TripID, mode: PlaceFormMode, observeItinerary: ObserveItineraryUseCase, savePlace: SavePlaceUseCase,
        deletePlace: DeletePlaceUseCase
    ) {
        self.tripId = tripId
        self.observeItinerary = observeItinerary
        self.savePlace = savePlace
        self.deletePlace = deletePlace
        state = PlaceFormUiState(mode: mode)
    }

    func observe() async {
        for await snapshot in ItinerarySnapshot.observe(tripId, using: observeItinerary) {
            guard let snapshot else {
                state.phase = .missing
                continue
            }
            state.trip = snapshot.trip
            state.days = snapshot.overview.days.map(\.day)
            state.places = snapshot.places
            if state.phase == .loading { prefill(snapshot) }
        }
    }

    /// Fills the form once from the route (create) or the stored place (edit).
    private func prefill(_ snapshot: ItinerarySnapshot) {
        switch state.mode {
        case .create(let dayId, let startMinute):
            // Participants always add to the Wishlist (FR-MAP-08).
            state.target = snapshot.trip.isOwner ? dayId : nil
            state.startMinute = startMinute
            state.durationMinutes = 60
            state.initialDraft = state.draft
            state.phase = .content
        case .edit(let id):
            guard let place = snapshot.places.first(where: { $0.id == id }) else {
                state.phase = .missing
                return
            }
            state.editing = place
            state.kind = place.kind
            state.target = place.dayId
            state.name = place.name
            state.note = place.note ?? ""
            state.url = place.url?.absoluteString ?? ""
            state.address = place.address ?? ""
            state.location = place.location
            // A hand-placed pin is never overwritten from the address unasked; an auto one follows address edits.
            state.isPinManual = place.location?.manual == true
            state.geoStatus = place.location != nil ? .found : .idle
            state.category = place.category
            state.startMinute = place.startMinute
            state.durationMinutes = place.kind == .place ? place.durationMinutes ?? 60 : nil
            state.costs = place.estimatedCosts.map { cost in
                CostLineInput(
                    label: cost.label ?? "",
                    amountText: MoneyFormat.editable(minor: cost.amount.amount, currency: cost.amount.currency),
                    currency: cost.amount.currency, type: cost.type
                )
            }
            state.initialDraft = state.draft
            state.phase = .content
        }
    }

    func send(_ intent: PlaceFormIntent) {
        switch intent {
        case .setKind(let kind): setKind(kind)
        case .setTarget(let day):
            state.target = state.isBudgetItem ? (day ?? state.days.first?.id) : day
        case .setName(let text): state.name = text
        case .setNote(let text): state.note = text
        case .setURL(let text): state.url = text
        case .setAddress(let text): setAddress(text)
        case .geocoded(let address, let result):
            guard address == state.address, !state.isPinManual else { return }
            switch result {
            case .found(let point):
                state.location = point
                state.geoStatus = .found
            case .notFound:
                state.location = nil
                state.geoStatus = .notFound
            case .offline:
                state.location = nil
                state.geoStatus = .offline
            }
        case .addressFocusLost:
            // Leaving the field looks up at once instead of waiting for the 1 s pause.
            if state.geoStatus == .searching && !state.isPinManual { geocode(after: 0) }
        case .relocate:
            state.isPinManual = false
            geocode(after: 0)
        case .openPinPicker: state.isPinPickerOpen = true
        case .closePinPicker: state.isPinPickerOpen = false
        case .pickPin(let point):
            geocodeTask?.cancel()
            state.location = point
            state.isPinManual = true
            state.geoStatus = .found
            state.isPinPickerOpen = false
        case .setCategory(let category):
            state.category = category
            state.isCategorySheetOpen = false
        case .openCategorySheet: state.isCategorySheetOpen = true
        case .closeCategorySheet: state.isCategorySheetOpen = false
        case .setStartMinute(let minute):
            state.startMinute = minute
            state.timeSheet = nil
        case .setDuration(let minutes):
            state.durationMinutes = minutes
            state.timeSheet = nil
        case .openTimeSheet(let sheet): state.timeSheet = sheet
        case .closeTimeSheet: state.timeSheet = nil
        case .addCost:
            if state.costs.count < 20 { state.costs.append(CostLineInput(currency: state.baseCurrency)) }
        case .removeCost(let id): state.costs.removeAll { $0.id == id }
        case .setCostLabel(let id, let text): updateCost(id) { $0.label = text }
        case .setCostAmount(let id, let text): updateCost(id) { $0.amountText = text }
        case .setCostType(let id, let type): updateCost(id) { $0.type = type }
        case .openCurrency(let id): state.currencyPickerLine = id
        case .pickCurrency(let code):
            if let id = state.currencyPickerLine { updateCost(id) { $0.currency = code } }
            state.currencyPickerLine = nil
        case .closeCurrency: state.currencyPickerLine = nil
        case .save: save()
        case .close:
            if state.isDirty { state.isDiscardConfirmVisible = true } else { effects.send(.close) }
        case .confirmDiscard:
            state.isDiscardConfirmVisible = false
            effects.send(.close)
        case .cancelDiscard: state.isDiscardConfirmVisible = false
        case .requestDelete: state.isConfirmingDelete = true
        case .cancelDelete: state.isConfirmingDelete = false
        case .confirmDelete: delete()
        }
    }

    /// Clearing the address clears the pin; otherwise look it up 1 s after typing stops (unless the pin is manual).
    private func setAddress(_ text: String) {
        state.address = text
        if text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            geocodeTask?.cancel()
            state.location = nil
            state.isPinManual = false
            state.geoStatus = .idle
        } else if !state.isPinManual {
            geocode(after: 1)
        }
    }

    private func geocode(after seconds: Double) {
        geocodeTask?.cancel()
        let address = state.address
        guard !address.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
        state.geoStatus = .searching
        geocodeTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(seconds))
            guard !Task.isCancelled else { return }
            let result = await Geocoding.locate(address)
            guard !Task.isCancelled else { return }
            self?.send(.geocoded(address: address, result))
        }
    }

    /// Budget items always live in a day and carry exactly one unlabeled amount (FR-MAP-22).
    private func setKind(_ kind: PlaceKind) {
        state.kind = kind
        if kind == .budgetItem {
            if state.target == nil { state.target = state.days.first?.id }
            if state.costs.isEmpty { state.costs = [CostLineInput(currency: state.baseCurrency)] }
            state.costs = Array(state.costs.prefix(1))
        }
    }

    private func updateCost(_ id: UUID, _ change: (inout CostLineInput) -> Void) {
        guard let index = state.costs.firstIndex(where: { $0.id == id }) else { return }
        change(&state.costs[index])
    }

    private func save() {
        state.attemptedSave = true
        guard state.canSave, let trip = state.trip else { return }
        let useCase = savePlace
        let editing = state.editing
        let draft = state.draft
        run { _ = try await useCase(trip: trip, editing: editing, draft: draft) }
    }

    private func delete() {
        state.isConfirmingDelete = false
        guard let trip = state.trip, let place = state.editing else { return }
        let useCase = deletePlace
        run { try await useCase(trip: trip, place: place) }
    }

    /// Single write, closes on success; failure keeps the form and shows E3/E4 copy.
    private func run(_ work: @escaping @Sendable () async throws -> Void) {
        guard !state.isSaving else { return }
        state.isSaving = true
        let what = state.name
        Task {
            defer { state.isSaving = false }
            do {
                try await work()
                effects.send(.close)
            } catch {
                effects.send(.snackbar(ItineraryText.writeError(error, what: what)))
            }
        }
    }
}
