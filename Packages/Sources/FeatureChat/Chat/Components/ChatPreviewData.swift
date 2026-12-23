import ChatDomain
import CoreModel
import Foundation
import TripDomain

enum ChatPreviewData {
    static let tripId = TripID("trip-dalat")

    static let trip = Trip(
        id: tripId, title: "Đà Lạt cuối tuần", description: "", icon: .plane, color: .blue, startDate: nil, endDate: nil,
        destinationName: nil, timezone: "Asia/Ho_Chi_Minh", baseCurrency: .vnd, status: .ongoing, archivedAt: nil,
        myMemberId: MemberID("m1"), myRole: .owner, isFavorite: false, favoritedAt: nil, joinURL: nil, hasExpenses: false,
        version: 1, memberCount: 4, chatEnabled: true
    )

    static let members = [
        TripMember(id: MemberID("m1"), tripId: tripId, userId: UserID("u1"), displayName: "Minh", role: .owner, isMe: true),
        TripMember(id: MemberID("m2"), tripId: tripId, userId: UserID("u2"), displayName: "Hùng", role: .participant),
        TripMember(id: MemberID("m3"), tripId: tripId, userId: UserID("u3"), displayName: "Lan", role: .participant),
        TripMember(id: MemberID("m4"), tripId: tripId, userId: UserID("u4"), displayName: "Trang", role: .participant),
    ]

    static func message(_ id: String, _ sender: String, _ body: String, minutesAgo: Double, _ status: SyncStatus = .synced) -> ChatMessage {
        ChatMessage(
            id: ChatMessageID(id), tripId: tripId, senderMemberId: MemberID(sender), body: body,
            createdAt: Date().addingTimeInterval(-minutesAgo * 60), syncStatus: status
        )
    }

    static let messages = [
        message("1", "m2", "Mấy giờ xuất phát vậy mọi người?", minutesAgo: 90),
        message("2", "m1", "6h sáng nhé, tập trung ở nhà Minh 👍", minutesAgo: 80),
        message("3", "m3", "Ok, nhớ mang áo khoác, tối lạnh lắm", minutesAgo: 10),
        message("4", "m1", "Mình mang thêm áo mưa", minutesAgo: 1, .pending),
    ]

    static let conversation = ChatUiState(
        tripId: tripId, trip: trip, members: members, messages: messages, isFetching: false, olderCursor: "older"
    )
    static let empty = ChatUiState(tripId: tripId, trip: trip, members: [members[0]], isFetching: false)
    static let rejected = ChatUiState(
        tripId: tripId, trip: trip, members: members,
        messages: [
            message("1", "m2", "Về tới nhà rồi nhé", minutesAgo: 30),
            message("2", "m1", "Cảm ơn cả nhà, chuyến đi vui quá", minutesAgo: 5, .rejected),
            message("3", "m1", "Hẹn chuyến sau nha", minutesAgo: 4, .pending),
        ],
        isFetching: false
    )
    static let loadError = ChatUiState(tripId: tripId, trip: trip, members: members, isFetching: false, loadError: .server)
    static let offline = ChatUiState(
        tripId: tripId, trip: trip, members: members,
        messages: [message("1", "m2", "Mai 7h ăn sáng ở chợ nha", minutesAgo: 20), message("2", "m1", "Ok", minutesAgo: 2, .pending)],
        isFetching: false, isOnline: false
    )
}
