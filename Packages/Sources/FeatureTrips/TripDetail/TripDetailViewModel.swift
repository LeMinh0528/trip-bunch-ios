import CoreModel
import CoreModelUI
import Foundation
import Presentation
import Sync
import TripDomain

@MainActor
final class TripDetailViewModel: ObservableObject {
    @Published private(set) var state: TripDetailUiState
    let effects = EffectQueue<TripDetailUiEffect>()

    private let trips: any TripRepository
    private let members: any MembersRepository
    private let observeSync: ObserveSyncStateUseCase
    private let connectivity: any Connectivity
    private let toggleFavorite: ToggleFavoriteUseCase
    private let changeStatus: ChangeTripStatusUseCase
    private let getJoinLink: GetJoinLinkUseCase

    init(
        tripId: TripID, tab: TripTab, showCreatedDialog: Bool, trips: any TripRepository,
        members: any MembersRepository, observeSync: ObserveSyncStateUseCase, connectivity: any Connectivity,
        toggleFavorite: ToggleFavoriteUseCase, changeStatus: ChangeTripStatusUseCase, getJoinLink: GetJoinLinkUseCase
    ) {
        self.trips = trips
        self.members = members
        self.observeSync = observeSync
        self.connectivity = connectivity
        self.toggleFavorite = toggleFavorite
        self.changeStatus = changeStatus
        self.getJoinLink = getJoinLink
        state = TripDetailUiState(tripId: tripId, selectedTab: tab, isCreatedDialogVisible: showCreatedDialog)
    }

    func observeTrip() async {
        for await trip in trips.observeTrip(state.tripId) {
            state.now = Date()
            if let trip {
                state.trip = trip
                state.loadError = nil
            } else if let previous = state.trip {
                // Deleted or no longer a member (FR-SYNC-08).
                effects.send(.message(tr("trd_removed", ["trip": previous.title]), isError: false))
                effects.send(.navigate(.removed))
            } else {
                state.loadError = tr(state.isOnline ? "trd_err_load_server" : "trd_err_load_offline")
            }
            state.isLoading = false
        }
    }

    func observeJoinRequests() async {
        for await requests in members.observeJoinRequests(state.tripId) {
            state.pendingJoinCount = state.trip?.isOwner == true ? requests.count : 0
        }
    }

    func observeSyncState() async {
        for await sync in observeSync() { state.sync = sync.trip(state.tripId) }
    }

    func observeConnectivity() async {
        for await online in connectivity.observeIsOnline() { state.isOnline = online }
    }

    func send(_ intent: TripDetailIntent) {
        switch intent {
        case .back: effects.send(.navigate(.back))
        case .selectTab(let tab): state.selectedTab = tab
        case .toggleFavorite: favorite()
        case .shareTapped, .createdShareTapped:
            state.isCreatedDialogVisible = false
            openInvite()
        case .showQr:
            state.isInviteVisible = false
            state.isQrVisible = true
        case .closeInvite: state.isInviteVisible = false
        case .closeQr: state.isQrVisible = false
        case .linkCopied: effects.send(.message(tr("inv_copied"), isError: false))
        case .editTapped:
            if let reason = state.editDisabledReason {
                effects.send(.message(reason, isError: false))
            } else {
                effects.send(.navigate(.edit))
            }
        case .historyTapped: effects.send(.navigate(.history))
        case .settingsTapped: effects.send(.navigate(.settings))
        case .syncTapped: effects.send(.navigate(.syncStatus))
        case .endTripTapped:
            if state.isOnline { state.isEndConfirmVisible = true } else {
                effects.send(.message(tr("ext_end_need_network"), isError: false))
            }
        case .confirmEnd: endTrip()
        case .cancelEnd: state.isEndConfirmVisible = false
        case .dismissPastEnd: state.pastEndDismissedOn = state.trip?.today(now: state.now)
        case .dismissCreatedDialog: state.isCreatedDialogVisible = false
        case .retry:
            state.isLoading = true
            state.loadError = nil
            Task {
                do { try await trips.refresh() } catch { state.loadError = ErrorText.loadBody(error) }
                state.isLoading = false
            }
        }
    }

    private func favorite() {
        guard let trip = state.trip else { return }
        Task {
            do { try await toggleFavorite(trip.id, isFavorite: !trip.isFavorite) } catch {
                effects.send(.message(tr("err_local_write_failed"), isError: true))
            }
        }
    }

    private func openInvite() {
        guard state.canShare else {
            effects.send(.message(tr("inv_archived"), isError: false))
            return
        }
        state.isInviteVisible = true
        guard state.trip?.joinURL == nil, state.isOnline else { return }
        Task {
            do { _ = try await getJoinLink(state.tripId) } catch {
                effects.send(.message(ErrorText.e3(tr("inv_err_link"), error: error), isError: true))
            }
        }
    }

    private func endTrip() {
        state.isEndConfirmVisible = false
        guard let trip = state.trip, !state.isEnding else { return }
        state.isEnding = true
        Task {
            defer { state.isEnding = false }
            do {
                try await changeStatus(trip, .end)
                state.selectedTab = .expenses
            } catch let error as AppError where error.code == .invalidTransition {
                effects.send(.rule(title: tr("err_trip_changed_title"), message: tr("err_trip_changed_unknown")))
            } catch {
                effects.send(.message(ErrorText.e3(tr("ext_err_end"), error: error), isError: true))
            }
        }
    }
}
