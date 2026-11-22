import CoreModel
import Foundation
import HistoryDomain

enum HistoryPreviewData {
    static let tripId = TripID("trip-dalat")

    static func entry(_ id: String, _ category: HistoryCategory, _ type: String, actor: String?, _ data: [String: String],
                      minutesAgo: Double) -> HistoryEntry {
        HistoryEntry(
            id: HistoryEventID(id), tripId: tripId, category: category, type: type,
            actorMemberId: actor.map { MemberID("m-\($0)") }, actorName: actor, data: data,
            occurredAt: Date().addingTimeInterval(-minutesAgo * 60), targetId: "target-\(id)", isOpenable: true
        )
    }

    static let entries = [
        entry("1", .expense, "expense_created", actor: "Minh", ["title": "Ăn tối hải sản", "amount": "800.000đ"], minutesAgo: 5),
        entry("2", .itinerary, "place_created", actor: "Lan", ["place": "Đồi chè", "n": "2"], minutesAgo: 30),
        entry("3", .itinerary, "place_created", actor: "Lan", ["place": "Cafe", "n": "2"], minutesAgo: 33),
        entry("4", .member, "member_approved", actor: "Minh", ["member": "Một người có tên rất dài để kiểm tra xuống dòng"], minutesAgo: 60),
        entry("5", .trip, "trip_started", actor: nil, [:], minutesAgo: 1_500),
    ]

    static var sections: [HistoryDaySection] { LoadHistoryUseCase.sections(entries, timeZone: .current) }

    static let content = HistoryUiState(isLoading: false, entries: entries)
    static let stale = HistoryUiState(isLoading: false, entries: entries, isStale: true, isOnline: false)
    static let empty = HistoryUiState(isLoading: false, filter: HistoryFilter(category: .settlement))
    static let error = HistoryUiState(isLoading: false, loadError: .offline, isOnline: false)
}
