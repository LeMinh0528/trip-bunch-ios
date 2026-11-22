import CoreModel
import CoreModelUI
import DesignSystem
import Foundation
import TripDomain
import UserDomain

@MainActor
final class TripFormViewModel: ObservableObject {
    @Published private(set) var state: TripFormUiState
    let effects = EffectQueue<TripFormUiEffect>()

    private let trips: any TripRepository
    private let auth: any AuthRepository
    private let connectivity: any Connectivity
    private let createTrip: CreateTripUseCase
    private let updateTrip: UpdateTripUseCase

    init(mode: TripFormMode, dependencies: TripsDependencies) {
        trips = dependencies.trips
        auth = dependencies.auth
        connectivity = dependencies.connectivity
        createTrip = CreateTripUseCase(trips: dependencies.trips)
        updateTrip = UpdateTripUseCase(trips: dependencies.trips)
        state = TripFormUiState(
            mode: mode,
            isLoading: true,
            draft: TripDraft(
                color: TripColorKey.allCases.randomElement() ?? .blue,
                timezone: TimeZone.current.identifier, baseCurrency: .vnd
            ),
            isDetailsExpanded: mode != .create
        )
    }

    /// Loads defaults (create) or the trip once (edit); later emissions never overwrite what the user typed.
    func load() async {
        switch state.mode {
        case .create:
            for await user in auth.observeSession() {
                state.ownerName = user?.displayName ?? ""
                if let currency = user?.defaultCurrency, !state.isDirty { state.draft.baseCurrency = currency }
                state.isLoading = false
                break
            }
        case .edit(let id):
            for await trip in trips.observeTrip(id) {
                if let trip {
                    state.draft = TripDraft(editing: trip)
                    state.currencyLocked = trip.hasExpenses
                } else {
                    state.notFound = true
                }
                state.isLoading = false
                break
            }
        }
    }

    func observeConnectivity() async {
        for await online in connectivity.observeIsOnline() { state.isOnline = online }
    }

    func send(_ intent: TripFormIntent) {
        switch intent {
        case .titleChanged(let text): edit { $0.title = String(text.prefix(100)) }
        case .messageChanged(let text): edit { $0.description = String(text.prefix(2000)) }
        case .iconSelected(let icon):
            edit { $0.icon = icon }
            state.sheet = nil
        case .colorSelected(let color): edit { $0.color = color }
        case .currencySelected(let code):
            if !state.currencyLocked { edit { $0.baseCurrency = code } }
            state.sheet = nil
        case .openSheet(let sheet):
            if sheet == .currency && state.currencyLocked { return }
            state.sheet = sheet
        case .dismissSheet: state.sheet = nil
        case .memberNameChanged(let index, let name):
            edit { if $0.placeholderNames.indices.contains(index) { $0.placeholderNames[index] = String(name.prefix(50)) } }
        case .addMember: edit { $0.placeholderNames.append("") }
        case .removeMember(let index):
            edit { if $0.placeholderNames.indices.contains(index) { $0.placeholderNames.remove(at: index) } }
        case .toggleDetails: state.isDetailsExpanded.toggle()
        case .startDateChanged(let date):
            edit { draft in
                draft.startDate = date
                if date == nil { draft.endDate = nil }
            }
        case .endDateChanged(let date): edit { $0.endDate = date }
        case .destinationChanged(let text): edit { $0.destinationName = String(text.prefix(100)) }
        case .save: save()
        case .closeTapped:
            if state.isDirty { state.isDiscardConfirmVisible = true } else { effects.send(.close) }
        case .confirmDiscard:
            state.isDiscardConfirmVisible = false
            effects.send(.close)
        case .cancelDiscard: state.isDiscardConfirmVisible = false
        }
    }

    private func edit(_ change: (inout TripDraft) -> Void) {
        change(&state.draft)
        state.isDirty = true
    }

    private func save() {
        guard state.canSave else { return }
        state.isSubmitting = true
        let draft = state.cleanedDraft
        let mode = state.mode
        let ownerName = state.ownerName
        Task {
            defer { state.isSubmitting = false }
            do {
                switch mode {
                case .create:
                    let trip = try await createTrip(draft, ownerName: ownerName)
                    effects.send(.created(trip.id))
                case .edit(let id):
                    // ponytail: names of places moved to the Wishlist (trf_moved_to_wishlist) are not surfaced yet;
                    // the placeholder repository never moves any.
                    _ = try await updateTrip(id, draft)
                    effects.send(.close)
                }
            } catch {
                let key = mode == .create ? "trf_err_create" : "trf_err_update"
                effects.send(.error(ErrorText.e3(tr(key, ["title": draft.title]), error: error)))
            }
        }
    }
}
