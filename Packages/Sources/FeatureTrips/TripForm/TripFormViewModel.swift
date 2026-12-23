import CoreModel
import CoreModelUI
import Foundation
import Presentation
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
    private let previewDateChange: PreviewDateChangeUseCase

    init(
        mode: TripFormMode, trips: any TripRepository, auth: any AuthRepository, connectivity: any Connectivity,
        createTrip: CreateTripUseCase, updateTrip: UpdateTripUseCase,
        previewDateChange: PreviewDateChangeUseCase
    ) {
        self.trips = trips
        self.auth = auth
        self.connectivity = connectivity
        self.createTrip = createTrip
        self.updateTrip = updateTrip
        self.previewDateChange = previewDateChange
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
                await loadFrequentCurrencies(default: user?.defaultCurrency)
                break
            }
        case .edit(let id):
            for await trip in trips.observeTrip(id) {
                if let trip {
                    state.draft = TripDraft(editing: trip)
                    state.currencyLocked = trip.hasExpenses
                    state.datesLocked = trip.status == .settling
                    state.savedStartDate = trip.startDate
                    state.iconRow = Self.row(movingToFront: trip.icon, in: state.iconRow)
                } else {
                    state.notFound = true
                }
                state.isLoading = false
                break
            }
            for await user in auth.observeSession() {
                await loadFrequentCurrencies(default: user?.defaultCurrency)
                break
            }
        }
    }

    /// Default currency, then base currencies of my trips (newest first; the store lists new trips first).
    private func loadFrequentCurrencies(default currency: CurrencyCode?) async {
        for await list in trips.observeTrips() {
            state.frequentCurrencies = frequentCurrencies(default: currency, tripCurrencies: list.map(\.baseCurrency))
            break
        }
    }

    /// The picked icon goes first; an icon already in the row just moves; the row keeps 8.
    static func row(movingToFront icon: TripIconKey, in row: [TripIconKey]) -> [TripIconKey] {
        Array(([icon] + row.filter { $0 != icon }).prefix(8))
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
        case .iconPicked(let icon):
            edit { $0.icon = icon }
            state.iconRow = Self.row(movingToFront: icon, in: state.iconRow)
            state.sheet = nil
        case .datesChosen(let start, let end):
            if start != state.draft.startDate || end != state.draft.endDate {
                edit { draft in
                    draft.startDate = start
                    draft.endDate = end
                }
            }
            state.sheet = nil
        case .timezoneSelected(let identifier):
            if state.isCreate && identifier != state.draft.timezone { edit { $0.timezone = identifier } }
            state.sheet = nil
        case .colorSelected(let color): edit { $0.color = color }
        case .currencySelected(let code):
            if !state.currencyLocked { edit { $0.baseCurrency = code } }
            state.sheet = nil
        case .openSheet(let sheet):
            if sheet == .currency && state.currencyLocked { return }
            if sheet == .timezone && !state.isCreate { return }
            if sheet == .dates && state.datesLocked { return }
            state.sheet = sheet
        case .dismissSheet: state.sheet = nil
        case .memberNameChanged(let index, let name):
            edit { if $0.placeholderNames.indices.contains(index) { $0.placeholderNames[index] = String(name.prefix(50)) } }
        case .addMember: edit { $0.placeholderNames.append("") }
        case .removeMember(let index):
            edit { if $0.placeholderNames.indices.contains(index) { $0.placeholderNames.remove(at: index) } }
        case .toggleDetails: state.isDetailsExpanded.toggle()
        case .destinationChanged(let text): edit { $0.destinationName = String(text.prefix(100)) }
        case .save: save()
        case .closeTapped:
            if state.isDirty { state.isDiscardConfirmVisible = true } else { effects.send(.close) }
        case .confirmDiscard:
            state.isDiscardConfirmVisible = false
            effects.send(.close)
        case .cancelDiscard: state.isDiscardConfirmVisible = false
        case .confirmShrink:
            state.shrink = nil
            save(confirmed: true)
        case .cancelShrink: state.shrink = nil
        case .movedToWishlistSeen:
            guard !state.movedToWishlist.isEmpty else { return }  // button + binding both report the close
            state.movedToWishlist = []
            effects.send(.close)
        }
    }

    private func edit(_ change: (inout TripDraft) -> Void) {
        change(&state.draft)
        state.isDirty = true
    }

    /// Edit: asks first when the new dates send places to the Wishlist (`confirmed` after "Lưu" in that dialog).
    private func save(confirmed: Bool = false) {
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
                    if !confirmed, let shrink = await previewDateChange(id, start: draft.startDate, end: draft.endDate) {
                        state.shrink = shrink
                        return
                    }
                    let moved = try await updateTrip(id, draft)
                    if moved.isEmpty { effects.send(.close) } else { state.movedToWishlist = moved }
                }
            } catch {
                let key = mode == .create ? "trf_err_create" : "trf_err_update"
                effects.send(.error(ErrorText.e3(tr(key, ["title": draft.title]), error: error)))
            }
        }
    }
}
