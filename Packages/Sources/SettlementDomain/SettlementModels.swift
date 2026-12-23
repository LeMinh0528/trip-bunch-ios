import CoreModel
import Foundation

public struct Settlement: Identifiable, Sendable, Equatable {
    public enum Status: String, Sendable { case pending, paid, cancelled }

    public let id: SettlementID
    public let tripId: TripID
    public let planRound: Int
    public let from: MemberID
    public let to: MemberID
    /// Base currency minor units.
    public let amount: Int64
    public var status: Status
    public var paidAt: Date?

    public init(
        id: SettlementID, tripId: TripID, planRound: Int, from: MemberID, to: MemberID, amount: Int64,
        status: Status, paidAt: Date? = nil
    ) {
        self.id = id
        self.tripId = tripId
        self.planRound = planRound
        self.from = from
        self.to = to
        self.amount = amount
        self.status = status
        self.paidAt = paidAt
    }
}

/// One row of "Từng người" (SCR-010) / totals of SCR-014. Base minor units.
public struct MemberBalance: Sendable, Equatable, Identifiable {
    public let memberId: MemberID
    public let paid: Int64
    public let share: Int64
    /// Σ paid settlements sent − received.
    public let settledNet: Int64
    /// paid − share + settledNet (Data Contracts §6.4.1).
    public let balance: Int64
    public var id: MemberID { memberId }
}

public struct PlanRow: Sendable, Equatable, Identifiable {
    public let settlement: Settlement
    public var id: SettlementID { settlement.id }
    public var isPaid: Bool { settlement.status == .paid }
}

/// SCR-010 money summary of a trip.
public struct TripBalances: Sendable, Equatable {
    public enum PlanMode: Sendable, Equatable {
        /// Ongoing: computed on device, not stored ("tạm tính").
        case provisional
        /// Settling: official plan, Mark complete enabled.
        case official
        /// Settled / archived.
        case readOnly
    }

    public let baseCurrency: CurrencyCode
    public let members: [MemberBalance]
    public let plan: [PlanRow]
    public let planMode: PlanMode
    public let totalSpent: Int64
    public let totalFund: Int64
    public let averagePerPerson: Int64

    public func balance(of member: MemberID) -> MemberBalance? { members.first { $0.memberId == member } }
    public var paidCount: Int { plan.filter(\.isPaid).count }
    /// Every balance is 0: nothing left to settle (archive needs no warning, SCR-022).
    public var isSettledUp: Bool { members.allSatisfy { $0.balance == 0 } }
}

/// SCR-014: why a member owes / is owed.
public struct BalanceBreakdown: Sendable, Equatable {
    public struct Item: Sendable, Equatable, Identifiable {
        public let expenseId: ExpenseID
        public let title: String
        public let spentAt: Date
        public let kind: ExpenseKind
        public let category: ExpenseCategory?
        public let payerName: String?
        public let paidBase: Int64
        public let shareBase: Int64
        public var id: ExpenseID { expenseId }
        public var net: Int64 { paidBase - shareBase }
    }

    public let memberId: MemberID
    public let baseCurrency: CurrencyCode
    public let totals: MemberBalance
    public let items: [Item]
    /// Paid settlements involving the member.
    public let settlements: [Settlement]
}
