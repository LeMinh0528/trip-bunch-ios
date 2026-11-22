import CoreModel
import DesignSystem
import Foundation
import SettlementDomain
import TripDomain

@MainActor
final class BalanceBreakdownViewModel: ObservableObject {
    @Published private(set) var state = BalanceBreakdownUiState()
    let effects = EffectQueue<BalanceBreakdownUiEffect>()
    let tripId: TripID
    private let memberId: MemberID
    private let deps: ExpenseDependencies

    init(tripId: TripID, memberId: MemberID, dependencies: ExpenseDependencies) {
        self.tripId = tripId
        self.memberId = memberId
        deps = dependencies
    }

    func observe() async {
        let stream = combineLatest(
            deps.trips.observeTrip(tripId), deps.members.observeMembers(tripId), deps.observeBreakdown(tripId, member: memberId)
        )
        for await (trip, members, breakdown) in stream {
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
