import CoreModel
import ExpenseDomain
import Foundation
import Money
import TripDomain

/// Everything the expense tab and the stats screen read about one trip (SCR-010 / SCR-013).
public struct TripExpenses: Sendable, Equatable {
    public let trip: Trip?
    public let members: [TripMember]
    public let expenses: [Expense]
    public let balances: TripBalances?
}

public struct ObserveTripExpensesUseCase: Sendable {
    private let tripMembers: ObserveTripMembersUseCase
    private let expenses: any ExpenseRepository
    private let balances: ObserveBalancesUseCase

    public init(tripMembers: ObserveTripMembersUseCase, expenses: any ExpenseRepository, balances: ObserveBalancesUseCase) {
        self.tripMembers = tripMembers
        self.expenses = expenses
        self.balances = balances
    }

    public func callAsFunction(_ tripId: TripID) -> AsyncStream<TripExpenses> {
        combineLatest(tripMembers(tripId), expenses.observeExpenses(tripId), balances(tripId)).mapStream { first, expenses, balances in
            TripExpenses(trip: first.trip, members: first.members, expenses: expenses, balances: balances)
        }
    }
}

public struct ObserveBalancesUseCase: Sendable {
    private let trips: any TripRepository
    private let members: any MembersRepository
    private let expenses: any ExpenseRepository
    private let settlements: any SettlementRepository

    public init(
        trips: any TripRepository, members: any MembersRepository, expenses: any ExpenseRepository,
        settlements: any SettlementRepository
    ) {
        self.trips = trips
        self.members = members
        self.expenses = expenses
        self.settlements = settlements
    }

    public func callAsFunction(_ tripId: TripID) -> AsyncStream<TripBalances?> {
        combineLatest(
            trips.observeTrip(tripId), members.observeMembers(tripId),
            expenses.observeExpenses(tripId), settlements.observeSettlements(tripId)
        ).mapStream { trip, members, expenses, settlements in
            guard let trip else { return nil }
            return Self.compute(trip: trip, members: members, expenses: expenses, settlements: settlements)
        }
    }

    public static func compute(
        trip: Trip, members: [TripMember], expenses: [Expense], settlements: [Settlement]
    ) -> TripBalances {
        let counted = expenses.filter { $0.syncStatus != .rejected }
        let paidTransfers = settlements.filter { $0.status == .paid }.map { Transfer(from: $0.from, to: $0.to, amount: $0.amount) }
        let memberIds = members.filter { member in member.isActive || counted.contains { $0.involves(member.id) } }.map(\.id)
        let balances = Settle.balances(members: memberIds, expenses: counted.map(\.ledger), paidSettlements: paidTransfers)

        let rows = memberIds.map { member -> MemberBalance in
            let paid = counted.reduce(0) { $0 + $1.paidBase(by: member) }
            let share = counted.reduce(0) { $0 + $1.shareBase(of: member) }
            let net = paidTransfers.reduce(0) { sum, t in sum + (t.from == member ? t.amount : 0) - (t.to == member ? t.amount : 0) }
            return MemberBalance(memberId: member, paid: paid, share: share, settledNet: net, balance: balances[member] ?? 0)
        }

        let mode: TripBalances.PlanMode = trip.isArchived || trip.status == .settled ? .readOnly
            : (trip.status == .settling ? .official : .provisional)
        let plan: [PlanRow]
        let round = settlements.map(\.planRound).max()
        if mode != .provisional, let round {
            plan = settlements.filter { $0.planRound == round && $0.status != .cancelled }.map { PlanRow(settlement: $0) }
        } else {
            // Provisional (or official plan not synced yet): minimise current balances on device (§6.4.2).
            let pending = Settle.minimize(balances).map { transfer in
                Settlement(
                    id: SettlementID("plan-\(trip.id.rawValue)-\(transfer.from.rawValue)-\(transfer.to.rawValue)"),
                    tripId: trip.id, planRound: 1, from: transfer.from, to: transfer.to, amount: transfer.amount,
                    status: .pending
                )
            }
            plan = pending.map { PlanRow(settlement: $0) }
        }

        let summary = ExpenseSummary(expenses: counted, activeMembers: members.filter(\.isActive).count)
        return TripBalances(
            baseCurrency: trip.baseCurrency, members: rows, plan: plan, planMode: mode,
            totalSpent: summary.totalSpent, totalFund: summary.totalFund, averagePerPerson: summary.averagePerPerson
        )
    }
}

public struct ObserveBalanceBreakdownUseCase: Sendable {
    private let balances: ObserveBalancesUseCase
    private let members: any MembersRepository
    private let expenses: any ExpenseRepository
    private let settlements: any SettlementRepository

    public init(balances: ObserveBalancesUseCase, members: any MembersRepository, expenses: any ExpenseRepository,
                settlements: any SettlementRepository) {
        self.balances = balances
        self.members = members
        self.expenses = expenses
        self.settlements = settlements
    }

    public func callAsFunction(_ tripId: TripID, member: MemberID) -> AsyncStream<BalanceBreakdown?> {
        combineLatest(
            balances(tripId), members.observeMembers(tripId), expenses.observeExpenses(tripId), settlements.observeSettlements(tripId)
        ).mapStream { balances, members, expenses, settlements in
            guard let balances, let totals = balances.balance(of: member) else { return nil }
            let names = Dictionary(members.map { ($0.id, $0.displayName) }, uniquingKeysWith: { first, _ in first })
            let items = expenses.filter { $0.syncStatus != .rejected && $0.involves(member) }
                .sorted { $0.spentAt > $1.spentAt }
                .map { expense in
                    BalanceBreakdown.Item(
                        expenseId: expense.id, title: expense.title, spentAt: expense.spentAt, kind: expense.kind,
                        category: expense.category,
                        payerName: expense.payers.first.flatMap { names[$0.memberId] },
                        paidBase: expense.paidBase(by: member), shareBase: expense.shareBase(of: member)
                    )
                }
            return BalanceBreakdown(
                memberId: member, baseCurrency: balances.baseCurrency, totals: totals, items: items,
                settlements: settlements.filter { $0.status == .paid && ($0.from == member || $0.to == member) }
            )
        }
    }
}

/// "Đã chuyển" (Mark complete): payer of the row, or Owner on a placeholder's row; settling only; online.
public enum SettlementPermissions {
    public static func canMark(_ row: PlanRow, trip: Trip, members: [TripMember]) -> Bool {
        guard trip.status == .settling, !trip.isArchived else { return false }
        if row.settlement.from == trip.myMemberId { return true }
        return trip.isOwner && members.first { $0.id == row.settlement.from }?.isPlaceholder == true
    }
}

public struct MarkSettlementPaidUseCase: Sendable {
    private let settlements: any SettlementRepository
    public init(settlements: any SettlementRepository) { self.settlements = settlements }
    public func callAsFunction(_ row: PlanRow, trip: Trip, members: [TripMember]) async throws {
        guard SettlementPermissions.canMark(row, trip: trip, members: members), !row.isPaid else { throw AppError(.forbidden) }
        try await settlements.markPaid(row.settlement)
    }
}

public struct UnmarkSettlementPaidUseCase: Sendable {
    private let settlements: any SettlementRepository
    public init(settlements: any SettlementRepository) { self.settlements = settlements }
    public func callAsFunction(_ row: PlanRow, trip: Trip, members: [TripMember]) async throws {
        guard SettlementPermissions.canMark(row, trip: trip, members: members), row.isPaid else { throw AppError(.forbidden) }
        try await settlements.unmarkPaid(row.settlement)
    }
}

/// CSV export built on device (FR-EXP-23, works offline). Column titles come from the caller (localized).
public struct ExportTripCsvUseCase: Sendable {
    public struct Labels: Sendable {
        public let date, item, category, kind, originalAmount, originalCurrency, fx, amountBase: String
        public let paidColumn: @Sendable (String) -> String
        public let shareColumn: @Sendable (String) -> String
        public let total, settled, remaining: String
        public let categoryName: @Sendable (ExpenseCategory?) -> String
        public let kindName: @Sendable (ExpenseKind) -> String

        public init(
            date: String, item: String, category: String, kind: String, originalAmount: String, originalCurrency: String,
            fx: String, amountBase: String, paidColumn: @escaping @Sendable (String) -> String,
            shareColumn: @escaping @Sendable (String) -> String, total: String, settled: String, remaining: String,
            categoryName: @escaping @Sendable (ExpenseCategory?) -> String, kindName: @escaping @Sendable (ExpenseKind) -> String
        ) {
            self.date = date
            self.item = item
            self.category = category
            self.kind = kind
            self.originalAmount = originalAmount
            self.originalCurrency = originalCurrency
            self.fx = fx
            self.amountBase = amountBase
            self.paidColumn = paidColumn
            self.shareColumn = shareColumn
            self.total = total
            self.settled = settled
            self.remaining = remaining
            self.categoryName = categoryName
            self.kindName = kindName
        }
    }

    public init() {}

    /// Amounts are written as plain minor-unit integers of each currency; the header names the currencies.
    /// ponytail: no major-unit decimals in CSV yet; format per Data Contracts §8 once its number format is fixed.
    public func callAsFunction(
        trip: Trip, members: [TripMember], expenses: [Expense], balances: TripBalances, labels: Labels
    ) -> String {
        let people = members.filter { member in member.isActive || expenses.contains { $0.involves(member.id) } }
        var header = [labels.date, labels.item, labels.category, labels.kind, labels.originalAmount,
                      labels.originalCurrency, labels.fx, labels.amountBase]
        header += people.flatMap { [labels.paidColumn($0.displayName), labels.shareColumn($0.displayName)] }
        var lines = [header]
        for expense in expenses.sorted(by: { $0.spentAt < $1.spentAt }) {
            var row = [
                DateFormatter.csvDate(expense.spentAt, timeZone: trip.timeZone), expense.title,
                labels.categoryName(expense.category), labels.kindName(expense.kind), String(expense.amount.amount),
                expense.amount.currency.rawValue, expense.fxRate.description, String(expense.amountBase),
            ]
            row += people.flatMap { [String(expense.paidBase(by: $0.id)), String(expense.shareBase(of: $0.id))] }
            lines.append(row)
        }
        let empty = Array(repeating: "", count: 8)
        lines.append([labels.total] + empty.dropFirst() + people.flatMap { p in
            let b = balances.balance(of: p.id)
            return [String(b?.paid ?? 0), String(b?.share ?? 0)]
        })
        lines.append([labels.settled] + empty.dropFirst() + people.flatMap { [String(balances.balance(of: $0.id)?.settledNet ?? 0), ""] })
        lines.append([labels.remaining] + empty.dropFirst() + people.flatMap { [String(balances.balance(of: $0.id)?.balance ?? 0), ""] })
        return lines.map { $0.map(Self.escape).joined(separator: ",") }.joined(separator: "\r\n")
    }

    static func escape(_ field: String) -> String {
        guard field.contains(where: { $0 == "," || $0 == "\"" || $0 == "\n" || $0 == "\r" }) else { return field }
        return "\"" + field.replacingOccurrences(of: "\"", with: "\"\"") + "\""
    }
}

extension DateFormatter {
    fileprivate static func csvDate(_ date: Date, timeZone: TimeZone) -> String {
        let local = LocalDate(date, in: timeZone)
        return String(format: "%04d-%02d-%02d", local.year, local.month, local.day)
    }
}
