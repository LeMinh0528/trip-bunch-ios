import CoreModel
import Foundation
import HistoryDomain
import TripDomain

struct HistoryUiState: Equatable {
    var isLoading = true
    var loadError: AppError.Code?
    var entries: [HistoryEntry] = []
    var nextCursor: String?
    var isStale = false
    var isOnline = true
    var filter = HistoryFilter()
    var members: [TripMember] = []
    var timeZone = TimeZone.current
    var expanded: Set<HistoryEventID> = []
    var showsActorPicker = false
    var isLoadingMore = false
    var loadMoreFailed = false

    var sections: [HistoryDaySection] { LoadHistoryUseCase.sections(entries, timeZone: timeZone) }
    var actorName: String? { members.first { $0.id == filter.actorMemberId }?.displayName }
}

enum HistoryIntent: Sendable {
    case retry
    case selectCategory(HistoryCategory?)
    case openActorPicker
    case selectActor(MemberID?)
    case dismissActorPicker
    case toggleGroup(HistoryEventID)
    case open(HistoryEntry)
    case loadMore
}

enum HistoryUiEffect: Sendable {
    case snackbar(String, retry: HistoryIntent?)
    case open(HistoryEntry)
}
