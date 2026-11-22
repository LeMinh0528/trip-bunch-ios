import CoreModel
import ExpenseDomain
import Foundation

enum ExpenseDetailPreviewData {
    typealias F = PreviewFixtures

    static var usd: ExpenseDetailUiState {
        ExpenseDetailUiState(
            phase: .content, trip: F.trip(), members: F.members, expense: F.expenses[2],
            revisions: .loaded([ExpenseRevision(
                version: 2, actorName: "Minh", createdAt: Date(),
                changes: [ExpenseRevision.Change(field: "amount", old: "20 USD", new: "25 USD")]
            )])
        )
    }

    static var rejectedOffline: ExpenseDetailUiState {
        ExpenseDetailUiState(
            phase: .content, trip: F.trip(), members: F.members, expense: F.expenses[4], revisions: .offline, isOnline: false
        )
    }

    static var revisionsFailed: ExpenseDetailUiState {
        ExpenseDetailUiState(phase: .content, trip: F.trip(), members: F.members, expense: F.expenses[0], revisions: .failed)
    }
}
