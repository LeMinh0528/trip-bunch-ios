import CoreModel
import Foundation
import Presentation
import SettlementDomain
import TripDomain

@MainActor
final class BalanceBreakdownViewModel: ObservableObject {
    @Published private(set) var state = BalanceBreakdownUiState()
    let effects = EffectQueue<BalanceBreakdownUiEffect>()
    let tripId: TripID
    private let memberId: MemberID
    private let observeTripMembers: ObserveTripMembersUseCase
    private let observeBreakdown: ObserveBalanceBreakdownUseCase

    init(
        tripId: TripID, memberId: MemberID, observeTripMembers: ObserveTripMembersUseCase,
        observeBreakdown: ObserveBalanceBreakdownUseCase
    ) {
        self.tripId = tripId
        self.memberId = memberId
        self.observeTripMembers = observeTripMembers
        self.observeBreakdown = observeBreakdown
    }

    func observe() async {
        let stream = combineLatest(observeTripMembers(tripId), observeBreakdown(tripId, member: memberId))
        for await (tripMembers, breakdown) in stream {
            let (trip, members) = (tripMembers.trip, tripMembers.members)
            state = BalanceBreakdownUiState(
                isLoading: false, trip: trip, members: members,
                member: members.first { $0.id == memberId }, content: breakdown.map { BalanceBreakdownUiState.Content($0) }
            )
        }
    }

    func send(_ intent: BalanceBreakdownIntent) {
        switch intent {
        case .openExpense(let id): effects.send(.openExpense(id))
        }
    }
}
