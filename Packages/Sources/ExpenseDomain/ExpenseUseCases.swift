import CoreModel
import Foundation
import Money
import TripDomain

/// FR-EXP-24: totals in base, `kind = expense` vs `transfer`.
public struct ExpenseSummary: Sendable, Equatable {
    public let totalSpent: Int64
    public let totalFund: Int64
    public let averagePerPerson: Int64

    public init(expenses: [Expense], activeMembers: Int) {
        let counted = expenses.filter { $0.syncStatus != .rejected }
        totalSpent = counted.filter { !$0.isTransfer }.reduce(0) { $0 + $1.amountBase }
        totalFund = counted.filter(\.isTransfer).reduce(0) { $0 + $1.amountBase }
        averagePerPerson = activeMembers > 0 ? totalSpent / Int64(activeMembers) : 0
    }
}

public enum ExpensePermissions {
    /// Creator edits/deletes; Owner too when the creator is no longer an active member (SCR-012 §2). Never when locked.
    public static func canEdit(_ expense: Expense, trip: Trip, members: [TripMember]) -> Bool {
        guard !trip.lockState.expensesLocked else { return false }
        if expense.createdBy == trip.myMemberId { return true }
        guard trip.isOwner else { return false }
        return members.first { $0.id == expense.createdBy }?.isActive != true
    }

    public static func canAddExpense(trip: Trip) -> Bool { !trip.lockState.expensesLocked }
}

/// Filters of "Mọi khoản chi" (FR-EXP-20).
public struct ExpenseFilter: Sendable, Equatable {
    public var category: ExpenseCategory?
    public var payer: MemberID?
    public var involvesMe: Bool

    public init(category: ExpenseCategory? = nil, payer: MemberID? = nil, involvesMe: Bool = false) {
        self.category = category
        self.payer = payer
        self.involvesMe = involvesMe
    }

    public var isActive: Bool { category != nil || payer != nil || involvesMe }

    public func apply(_ expenses: [Expense], me: MemberID) -> [Expense] {
        expenses.filter { expense in
            (category == nil || expense.category == category)
                && (payer == nil || expense.payers.contains { $0.memberId == payer })
                && (!involvesMe || expense.involves(me))
        }
        .sorted { $0.spentAt > $1.spentAt }
    }
}

public enum ExpenseDraftError: Error, Equatable, Sendable {
    case titleRequired
    case amountNotPositive
    case fxRequired
    case split(MoneyError)
}

/// Live split preview of the form (Data Contracts §5.4.1–5.4.2, shared vectors).
public enum PreviewSplitUseCase {
    public static func compute(_ draft: ExpenseDraft, base: CurrencyCode) throws -> ComputedExpense {
        guard draft.amount.amount > 0 else { throw ExpenseDraftError.amountNotPositive }
        let rate: DecimalNumber
        if draft.amount.currency == base {
            rate = DecimalNumber(1)
        } else {
            guard let fx = draft.fxRate, fx.isPositive else { throw ExpenseDraftError.fxRequired }
            rate = fx
        }
        do {
            return try Split.expense(
                amount: draft.amount.amount, currency: draft.amount.currency, base: base, rate: rate,
                payers: draft.payers, split: draft.split
            )
        } catch let error as MoneyError {
            throw ExpenseDraftError.split(error)
        }
    }
}

public struct SaveExpenseUseCase: Sendable {
    private let expenses: any ExpenseRepository
    public init(expenses: any ExpenseRepository) { self.expenses = expenses }

    /// Creates (`existing == nil`, new UUID v7) or updates. Throws `AppError(.tripLocked)` when expenses are locked,
    /// `ExpenseDraftError` when invalid.
    @discardableResult
    public func callAsFunction(trip: Trip, existing: Expense?, draft: ExpenseDraft) async throws -> Expense {
        guard !trip.lockState.expensesLocked else { throw AppError(.tripLocked) }
        let title = draft.title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty else { throw ExpenseDraftError.titleRequired }
        let computed = try PreviewSplitUseCase.compute(draft, base: trip.baseCurrency)
        let inputs: [MemberID: DecimalNumber] = switch draft.split {
        case .percent(let values), .shares(let values): values
        case .exact(let values): values.mapValues { DecimalNumber($0) }
        case .equal: [:]
        }
        let method: SplitMethod = switch draft.split {
        case .equal: .equal
        case .exact: .exact
        case .percent: .percent
        case .shares: .shares
        }
        let expense = Expense(
            id: existing?.id ?? .make(),
            tripId: trip.id,
            kind: draft.kind,
            title: title,
            amount: draft.amount,
            fxRate: draft.amount.currency == trip.baseCurrency ? DecimalNumber(1) : (draft.fxRate ?? DecimalNumber(1)),
            fxSource: draft.amount.currency == trip.baseCurrency ? .sameCurrency : draft.fxSource,
            amountBase: computed.amountBase,
            category: draft.kind == .transfer ? nil : draft.category,
            spentAt: draft.spentAt,
            splitMethod: draft.kind == .transfer ? .equal : method,
            payers: computed.payers.map { ExpenseShare(memberId: $0.memberId, amount: $0.amount, amountBase: $0.amountBase) },
            splits: computed.splits.map {
                ExpenseShare(memberId: $0.memberId, inputValue: inputs[$0.memberId], amount: $0.amount, amountBase: $0.amountBase)
            },
            note: draft.note.isEmpty ? nil : draft.note,
            createdBy: existing?.createdBy ?? trip.myMemberId,
            version: existing?.version ?? 1,
            syncStatus: .pending
        )
        try await expenses.save(expense, isNew: existing == nil)
        return expense
    }
}

public struct DeleteExpenseUseCase: Sendable {
    private let expenses: any ExpenseRepository
    public init(expenses: any ExpenseRepository) { self.expenses = expenses }
    public func callAsFunction(_ expense: Expense, trip: Trip, members: [TripMember]) async throws {
        guard ExpensePermissions.canEdit(expense, trip: trip, members: members) else { throw AppError(.forbidden) }
        try await expenses.delete(expense.id)
    }
}

public struct GetExpenseRevisionsUseCase: Sendable {
    private let expenses: any ExpenseRepository
    public init(expenses: any ExpenseRepository) { self.expenses = expenses }
    public func callAsFunction(_ id: ExpenseID) async throws -> [ExpenseRevision] { try await expenses.revisions(id) }
}

public struct GetExpenseStatsUseCase: Sendable {
    private let expenses: any ExpenseRepository
    public init(expenses: any ExpenseRepository) { self.expenses = expenses }
    public func callAsFunction(_ tripId: TripID) async throws -> ExpenseStats { try await expenses.stats(tripId) }
}

public struct RequestTripReportUseCase: Sendable {
    private let expenses: any ExpenseRepository
    public init(expenses: any ExpenseRepository) { self.expenses = expenses }
    public func callAsFunction(_ tripId: TripID) async throws -> ReportJob { try await expenses.requestReport(tripId) }
}

public struct GetMySpendingUseCase: Sendable {
    private let expenses: any ExpenseRepository
    public init(expenses: any ExpenseRepository) { self.expenses = expenses }

    public func callAsFunction(period: StatsPeriod, anchor: LocalDate, weekStartsOn: Int) async throws -> SpendingOverview {
        try await expenses.myStats(period: period, anchor: anchor, weekStartsOn: weekStartsOn)
    }

    public func cached(period: StatsPeriod, anchor: LocalDate) async -> SpendingOverview? {
        await expenses.cachedMyStats(period: period, anchor: anchor)
    }

    /// Inclusive range of the period containing `anchor` (week start from the device setting).
    public static func range(period: StatsPeriod, anchor: LocalDate, weekStartsOn: Int) -> ClosedRange<LocalDate> {
        switch period {
        case .week:
            var calendar = Calendar(identifier: .gregorian)
            calendar.timeZone = TimeZone(identifier: "UTC") ?? .current
            let weekday = calendar.component(.weekday, from: anchor.startOfDay(in: calendar.timeZone))
            let offset = (weekday - weekStartsOn + 7) % 7
            let start = anchor.adding(days: -offset)
            return start...start.adding(days: 6)
        case .month:
            let start = LocalDate(year: anchor.year, month: anchor.month, day: 1)
            let next = anchor.month == 12 ? LocalDate(year: anchor.year + 1, month: 1, day: 1)
                : LocalDate(year: anchor.year, month: anchor.month + 1, day: 1)
            return start...next.adding(days: -1)
        case .year:
            return LocalDate(year: anchor.year, month: 1, day: 1)...LocalDate(year: anchor.year, month: 12, day: 31)
        }
    }

    /// Anchor of the previous (-1) / next (+1) period.
    public static func shift(period: StatsPeriod, anchor: LocalDate, by step: Int) -> LocalDate {
        switch period {
        case .week: return anchor.adding(days: 7 * step)
        case .month:
            let index = anchor.year * 12 + (anchor.month - 1) + step
            return LocalDate(year: index / 12, month: index % 12 + 1, day: 1)
        case .year: return LocalDate(year: anchor.year + step, month: 1, day: 1)
        }
    }
}

/// FR-EXP-06 rate prefill for a foreign currency: the trip's rate, else the latest reference rate (stale after 7 days),
/// else nil (the rate field stays empty and required).
public struct ResolveDefaultFxRateUseCase: Sendable {
    public enum Result: Sendable, Equatable {
        case tripRate(DecimalNumber)
        case reference(DecimalNumber, asOf: LocalDate, isStale: Bool)
    }

    private let expenses: any ExpenseRepository
    public init(expenses: any ExpenseRepository) { self.expenses = expenses }

    public func callAsFunction(
        _ currency: CurrencyCode, base: CurrencyCode, tripRates: [FxRate], today: LocalDate
    ) async -> Result? {
        if let rate = tripRates.first(where: { $0.currency == currency }) { return .tripRate(rate.rateToBase) }
        guard let reference = try? await expenses.referenceRate(currency, base: base) else { return nil }
        return .reference(reference.rate, asOf: reference.asOf, isStale: reference.asOf.days(until: today) > 7)
    }
}
