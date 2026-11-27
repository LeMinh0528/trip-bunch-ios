import CoreModel
import Foundation
import TripDomain

enum MembersPreviewData {
    static let tripId = TripID("trip-dalat")

    static let trip = Trip(
        id: tripId, title: "Đà Lạt cuối tuần", description: "Tập trung 6h sáng", icon: .plane, color: .blue,
        startDate: LocalDate(year: 2026, month: 12, day: 12), endDate: LocalDate(year: 2026, month: 12, day: 14),
        destinationName: "Đà Lạt", timezone: "Asia/Ho_Chi_Minh", baseCurrency: .vnd, status: .planning, archivedAt: nil,
        myMemberId: MemberID("m1"), myRole: .owner, isFavorite: false, favoritedAt: nil,
        joinURL: URL(string: "https://tripbunchapp.com/i/k3P9xQ2mZ7vT1bW4nR8yLq"), hasExpenses: false, version: 1
    )

    static var tripWithoutLink: Trip {
        var copy = trip
        copy.joinURL = nil
        return copy
    }

    static let members = [
        TripMember(id: MemberID("m1"), tripId: tripId, userId: UserID("u1"), displayName: "Minh", role: .owner, isMe: true),
        TripMember(id: MemberID("m2"), tripId: tripId, userId: UserID("u2"), displayName: "Hùng Nguyễn Văn Một Cái Tên Rất Dài",
                   role: .participant, claimedAt: Date()),
        TripMember(id: MemberID("m3"), tripId: tripId, userId: nil, displayName: "Phúc", role: .participant),
    ]

    static let requests = [
        JoinRequest(id: JoinRequestID("r1"), tripId: tripId, requesterName: "Thảo Nguyễn", claimMemberId: MemberID("m3"),
                    claimName: "Phúc", newDisplayName: nil, createdAt: Date().addingTimeInterval(-300), status: .pending),
        JoinRequest(id: JoinRequestID("r2"), tripId: tripId, requesterName: "Khoa Trần", claimMemberId: nil,
                    claimName: nil, newDisplayName: "Khoa", createdAt: Date().addingTimeInterval(-3_600), status: .pending),
    ]

    /// Seven pending requests, newest first (wireframe 06 "Tất cả yêu cầu chờ duyệt").
    static let manyRequests: [JoinRequest] = [
        ("Thảo Nguyễn", nil), ("Khoa Trần", "Khoa"), ("Duy Phạm", "Duy"), ("Ngọc Anh", nil), ("Bảo Lê", "Bảo"),
        ("Vy Hoàng", "Vy"), ("Tuấn", "Tuấn"),
    ].enumerated().map { index, entry in
        JoinRequest(id: JoinRequestID("p\(index)"), tripId: tripId, requesterName: entry.0,
                    claimMemberId: entry.1 == nil ? MemberID("m3") : nil, claimName: entry.1 == nil ? "Phúc" : nil,
                    newDisplayName: entry.1, createdAt: Date().addingTimeInterval(-600 * Double(index + 1)), status: .pending)
    }

    static let ownerState = MembersUiState(isLoading: false, trip: trip, members: members, requests: requests)
    static let manyPendingState = MembersUiState(isLoading: false, trip: trip, members: members, requests: manyRequests)
    static let aloneState = MembersUiState(isLoading: false, trip: trip, members: [members[0]])
    static let offlineState = MembersUiState(isLoading: false, trip: tripWithoutLink, members: members, isOnline: false)

    static var participantState: MembersUiState {
        var participantTrip = trip
        participantTrip.myRole = .participant
        var list = members
        list[0].isMe = false
        list[1].isMe = true
        return MembersUiState(isLoading: false, trip: participantTrip, members: list)
    }
}
