import CoreModel
import CoreModelUI
import Foundation
import Presentation
import Sync
import TripDomain

@MainActor
final class TripSettingsViewModel: ObservableObject {
    @Published private(set) var state: TripSettingsUiState
    let effects = EffectQueue<TripSettingsUiEffect>()

    private let trips: any TripRepository
    private let members: any MembersRepository
    private let observeSync: ObserveSyncStateUseCase
    private let connectivity: any Connectivity
    private let changeStatus: ChangeTripStatusUseCase
    private let setArchived: SetTripArchivedUseCase
    private let deleteTrip: DeleteTripUseCase
    private let leaveTrip: LeaveTripUseCase
    private let transferOwner: TransferOwnerUseCase
    private let setFxRate: SetFxRateUseCase

    init(
        tripId: TripID, trips: any TripRepository, members: any MembersRepository,
        observeSync: ObserveSyncStateUseCase, connectivity: any Connectivity, changeStatus: ChangeTripStatusUseCase,
        setArchived: SetTripArchivedUseCase, deleteTrip: DeleteTripUseCase, leaveTrip: LeaveTripUseCase,
        transferOwner: TransferOwnerUseCase, setFxRate: SetFxRateUseCase
    ) {
        self.trips = trips
        self.members = members
        self.observeSync = observeSync
        self.connectivity = connectivity
        self.changeStatus = changeStatus
        self.setArchived = setArchived
        self.deleteTrip = deleteTrip
        self.leaveTrip = leaveTrip
        self.transferOwner = transferOwner
        self.setFxRate = setFxRate
        state = TripSettingsUiState(tripId: tripId)
    }

    func observeTrip() async {
        for await trip in trips.observeTrip(state.tripId) {
            state.trip = trip
            state.isLoading = false
        }
    }

    func observeMembers() async {
        for await list in members.observeMembers(state.tripId) { state.members = list }
    }

    func observeRates() async {
        for await rates in trips.observeFxRates(state.tripId) { state.rates = rates }
    }

    func observeSyncState() async {
        // ponytail: counts every expense mutation of the trip; filter by author once SyncItem carries it.
        for await sync in observeSync() {
            state.pendingExpenseCount = sync.trip(state.tripId)?.items.filter { $0.entity == .expense }.count ?? 0
        }
    }

    func observeConnectivity() async {
        for await online in connectivity.observeIsOnline() { state.isOnline = online }
    }

    func send(_ intent: TripSettingsIntent) {
        switch intent {
        case .editTapped: effects.send(.editTrip)
        case .back: effects.send(.back)
        case .transitionTapped(let transition): state.confirm = .transition(transition)
        case .archiveTapped: state.confirm = .archive
        case .unarchiveTapped: state.confirm = .unarchive
        case .leaveTapped:
            if state.isOwner {
                effects.send(.explain(TripSettingsExplain(title: tr("tse_leave"), message: tr("tse_leave_owner_first"))))
            } else {
                state.confirm = .leave
            }
        case .transferTapped: state.sheet = .transferOwner
        case .transferPicked(let member):
            state.sheet = nil
            state.confirm = .transfer(member)
        case .deleteTapped:
            state.deleteText = ""
            state.sheet = .delete
        case .deleteTextChanged(let text): state.deleteText = text
        case .confirmDelete: delete()
        case .addRateTapped: openRate(nil)
        case .editRateTapped(let code): openRate(code)
        case .saveRate(let code, let text): saveRate(code, text)
        case .confirm: runConfirmed()
        case .cancelConfirm: state.confirm = nil
        case .dismissSheet: state.sheet = nil
        case .viewMyBalance:
            if let me = state.trip?.myMemberId { effects.send(.myBalance(me)) }
        }
    }

    private func openRate(_ code: CurrencyCode?) {
        state.fxError = nil
        state.sheet = .fxRate(code)
    }

    private func saveRate(_ code: CurrencyCode, _ text: String) {
        guard let trip = state.trip else { return }
        guard let rate = DecimalNumber(string: text), rate.isPositive else {
            state.fxError = tr("tse_err_fx_invalid")
            return
        }
        run(errorKey: "tse_err_fx_save", args: ["currency": code.rawValue]) { [setFxRate] in
            try await setFxRate(trip.id, currency: code, rateText: rate.description)
        } onSuccess: { $0.state.sheet = nil }
    }

    private func delete() {
        guard let trip = state.trip, state.deleteMatches else { return }
        let typed = state.deleteText
        run(errorKey: "tse_err_delete", args: ["trip": trip.title]) { [deleteTrip] in
            try await deleteTrip(trip, typedTitle: typed)
        } onSuccess: { model in
            model.state.sheet = nil
            model.effects.send(.removed)
        }
    }

    private func runConfirmed() {
        guard let trip = state.trip, let confirm = state.confirm else { return }
        state.confirm = nil
        switch confirm {
        case .transition(let transition):
            let key = switch transition {
            case .start: "tse_err_start"
            case .end: "ext_err_end"
            case .reopen: "tse_err_reopen"
            }
            run(errorKey: key) { [changeStatus] in try await changeStatus(trip, transition) }
        case .archive:
            run(errorKey: "tse_err_archive") { [setArchived] in try await setArchived(trip.id, archived: true) }
        case .unarchive:
            run(errorKey: "tse_err_unarchive") { [setArchived] in try await setArchived(trip.id, archived: false) }
        case .leave:
            run(errorKey: "tse_err_leave", args: ["trip": trip.title]) { [leaveTrip] in try await leaveTrip(trip) } onSuccess: {
                $0.effects.send(.removed)
            }
        case .transfer(let member):
            run(errorKey: "tse_err_transfer", args: ["name": member.displayName]) { [transferOwner] in
                try await transferOwner(trip.id, to: member)
            }
        }
    }

    /// Online-only write: one at a time, E4 for rule refusals, E3 snackbar otherwise.
    private func run(
        errorKey: String, args: [String: String] = [:],
        _ work: @escaping @Sendable () async throws -> Void,
        onSuccess: @escaping @MainActor (TripSettingsViewModel) -> Void = { _ in }
    ) {
        guard state.canAct else { return }
        state.isSubmitting = true
        Task {
            defer { state.isSubmitting = false }
            do {
                try await work()
                onSuccess(self)
            } catch let error as AppError where error.code == .invalidTransition {
                effects.send(.explain(TripSettingsExplain(
                    title: tr("err_trip_changed_title"), message: tr("err_trip_changed_unknown"), tripChanged: true
                )))
            } catch let error as AppError where error.code == .memberHasBalance {
                let amount = error.details["amount"] ?? ""
                let owed = error.details["direction"] == "owed"
                effects.send(.explain(TripSettingsExplain(
                    title: tr("tse_leave"), message: tr(owed ? "tse_err_leave_owed" : "tse_err_leave_owes", ["amount": amount]),
                    showsBalanceAction: true
                )))
            } catch let error as AppError where error.code == .forbidden {
                effects.send(.explain(TripSettingsExplain(title: tr("err_not_owner_title"), message: tr("err_not_owner_body"))))
            } catch {
                effects.send(.error(ErrorText.e3(tr(errorKey, args), error: error)))
            }
        }
    }
}
