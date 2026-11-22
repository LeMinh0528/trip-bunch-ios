import CoreModel
import Foundation
import SettlementDomain

enum BalanceBreakdownPreviewData {
    typealias F = PreviewFixtures

    private static func state(_ member: MemberID, settlements: [Settlement] = [], withItems: Bool = true) -> BalanceBreakdownUiState {
        let trip = F.trip()
        let balances = F.balances(trip, settlements: settlements)
        let totals = balances.balance(of: member)
        let lines = F.expenses.filter { withItems && $0.syncStatus != .rejected && $0.involves(member) }.map {
            BalanceBreakdownUiState.Line(
                expenseId: $0.id, title: $0.title, spentAt: $0.spentAt, kind: $0.kind, category: $0.category,
                payerName: "Minh", paidBase: $0.paidBase(by: member), shareBase: $0.shareBase(of: member)
            )
        }
        let content = BalanceBreakdownUiState.Content(
            currency: .vnd, paid: totals?.paid ?? 0, share: totals?.share ?? 0, settledNet: totals?.settledNet ?? 0,
            balance: withItems ? totals?.balance ?? 0 : 0, items: lines, settlements: settlements.filter { $0.status == .paid }
        )
        return BalanceBreakdownUiState(
            isLoading: false, trip: trip, members: F.members, member: F.members.first { $0.id == member }, content: content
        )
    }

    static var lan: BalanceBreakdownUiState { state(F.lan) }

    static var me: BalanceBreakdownUiState {
        state(F.minh, settlements: [Settlement(
            id: SettlementID("s1"), tripId: F.tripId, planRound: 1, from: F.phuc, to: F.minh, amount: 100_000,
            status: .paid, paidAt: Date()
        )])
    }

    static var empty: BalanceBreakdownUiState { state(F.phuc, withItems: false) }
}
