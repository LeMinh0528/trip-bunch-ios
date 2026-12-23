import CoreModel
import CoreModelUI
import Foundation
import Presentation
import Sync
import TripDomain

@MainActor
final class SyncStatusViewModel: ObservableObject {
    @Published private(set) var state: SyncStatusUiState
    let effects = EffectQueue<SyncStatusUiEffect>()
    private let observeState: ObserveSyncStateUseCase
    private let discard: DiscardSyncItemUseCase
    private let retry: RetrySyncItemUseCase
    private let trips: any TripRepository
    private let connectivity: any Connectivity

    init(
        focusTrip: TripID?, observeState: ObserveSyncStateUseCase, discard: DiscardSyncItemUseCase,
        retry: RetrySyncItemUseCase, trips: any TripRepository, connectivity: any Connectivity
    ) {
        self.retry = retry
        state = SyncStatusUiState(focusTrip: focusTrip)
        self.observeState = observeState
        self.discard = discard
        self.trips = trips
        self.connectivity = connectivity
    }

    func observe() async {
        await withTaskGroup(of: Void.self) { group in
            group.addTask { await self.observeConnectivity() }
            group.addTask { await self.observeBlocks() }
        }
    }

    private func observeConnectivity() async {
        for await online in connectivity.observeIsOnline() { state.isOnline = online }
    }

    private func observeBlocks() async {
        for await (sync, trips) in combineLatest(observeState(), trips.observeTrips()) {
            state.blocks = sync.trips.map { block in
                let trip = trips.first { $0.id == block.tripId }
                return .init(sync: block, title: trip?.title, icon: trip?.icon ?? .plane, color: trip?.color ?? .slate)
            }
            state.isLoading = false
        }
    }

    func send(_ intent: SyncStatusIntent) {
        switch intent {
        case .editTapped(let item): effects.send(.edit(item))
        case .resendTapped(let item): resend(item)
        case .discardTapped(let item): state.pendingDiscard = item
        case .discardCancelled: state.pendingDiscard = nil
        case .discardConfirmed: discardPending()
        }
    }

    /// SYN-08: back in the queue with the same id; offline it simply waits there.
    private func resend(_ item: SyncItem) {
        let retry = self.retry
        Task {
            do { try await retry(item.id) } catch { effects.send(.error(tr("err_local_write_failed"))) }
        }
    }

    private func discardPending() {
        guard let item = state.pendingDiscard, state.discardingId == nil, state.isOnline || item.entity == .chatMessage else { return }
        state.pendingDiscard = nil
        state.discardingId = item.id
        let discard = self.discard
        Task {
            do {
                try await discard(item.id)
            } catch {
                effects.send(.error(ErrorText.e3(tr("syn_err_discard"), error: error)))
            }
            state.discardingId = nil
        }
    }
}
