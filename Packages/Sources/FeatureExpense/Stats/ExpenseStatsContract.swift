import CoreModel
import ExpenseDomain
import Foundation
import TripDomain

struct ExpenseStatsUiState: Equatable {
    enum Chart: Equatable { case loading, loaded(ExpenseStats), offline, failed }
    enum Pdf: Equatable { case idle, generating, ready(URL) }

    var trip: Trip?
    var chart: Chart = .loading
    var pdf: Pdf = .idle
    var isOnline = true
    var csv: CsvFile?

    /// "Theo ngày" bars + average of the loaded stats over the trip dates.
    var dailySpending: DailySpending? {
        guard case .loaded(let stats) = chart else { return nil }
        return DailySpending(stats: stats, tripStart: trip?.startDate, tripEnd: trip?.endDate)
    }
}

enum ExpenseStatsIntent {
    case retryChart
    case exportPdf
    case openPdf
}

enum ExpenseStatsUiEffect: Sendable {
    case openURL(URL)
    case snackbar(String, retry: Bool)
}
