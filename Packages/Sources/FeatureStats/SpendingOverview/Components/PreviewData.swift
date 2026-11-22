import CoreModel
import ExpenseDomain
import Foundation

enum StatsPreviewData {
    static let monthRange = LocalDate(year: 2026, month: 11, day: 1)...LocalDate(year: 2026, month: 11, day: 30)

    static let month = SpendingOverview(
        period: .month, start: monthRange.lowerBound, end: monthRange.upperBound,
        travel: .init(tripCount: 2, dayCount: 5, destinationCount: 2, favoriteCount: 1),
        totals: [.init(currency: .vnd, tripCount: 2, myPaid: 3_450_000, myShare: 2_900_000, tripTotal: 11_200_000)],
        buckets: [
            .init(start: LocalDate(year: 2026, month: 11, day: 8), currency: .vnd, myPaid: 2_000_000),
            .init(start: LocalDate(year: 2026, month: 11, day: 22), currency: .vnd, myPaid: 1_450_000),
        ],
        byCategory: [
            .init(currency: .vnd, category: .food, myShare: 1_218_000),
            .init(currency: .vnd, category: .stay, myShare: 870_000),
            .init(currency: .vnd, category: .transport, myShare: 522_000),
            .init(currency: .vnd, category: .sight, myShare: 290_000),
        ],
        trips: [
            .init(tripId: TripID("t1"), title: "Hội An", icon: .city, color: .purple, isFavorite: true,
                  startDate: LocalDate(year: 2026, month: 11, day: 8), endDate: LocalDate(year: 2026, month: 11, day: 10),
                  destinationName: "Hội An", daysInPeriod: 3, baseCurrency: .vnd, myPaid: 2_000_000, myShare: 1_600_000),
            .init(tripId: TripID("t2"), title: "Cắm trại Ba Vì với một cái tên rất dài", icon: .camping, color: .teal,
                  isFavorite: false, startDate: LocalDate(year: 2026, month: 11, day: 22),
                  endDate: LocalDate(year: 2026, month: 11, day: 23), destinationName: "Ba Vì", daysInPeriod: 2,
                  baseCurrency: .vnd, myPaid: 1_450_000, myShare: 1_300_000),
        ],
        fetchedAt: Date()
    )

    static let anchor = LocalDate(year: 2026, month: 11, day: 22)

    static let content = SpendingOverviewUiState(anchor: anchor, today: anchor, overview: month, isLoading: false)
    static let stale = SpendingOverviewUiState(anchor: anchor, today: anchor, overview: month, isLoading: false, isStale: true, isOnline: false)
    static let empty = SpendingOverviewUiState(
        anchor: anchor, today: anchor,
        overview: SpendingOverview(period: .month, start: monthRange.lowerBound, end: monthRange.upperBound,
                                   travel: .init(tripCount: 0, dayCount: 0, destinationCount: 0, favoriteCount: 0),
                                   totals: [], buckets: [], byCategory: [], trips: [], fetchedAt: Date()),
        isLoading: false
    )
    static let offlineNoCache = SpendingOverviewUiState(period: .year, anchor: anchor, today: anchor, isLoading: false,
                                                        loadError: .offline, isOnline: false)
}
