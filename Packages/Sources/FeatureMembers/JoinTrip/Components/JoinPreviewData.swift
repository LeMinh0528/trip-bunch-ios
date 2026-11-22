import CoreModel
import Foundation
import TripDomain

enum JoinPreviewData {
    static let tripId = TripID("trip-hoian")

    static let preview = JoinPreview(
        token: "k3P9xQ2mZ7vT1bW4nR8yLq", tripId: tripId, tripTitle: "Hội An", icon: .city, color: .purple,
        startDate: LocalDate(year: 2026, month: 12, day: 12), endDate: LocalDate(year: 2026, month: 12, day: 14),
        ownerName: "Trang", memberNames: ["Trang", "Lan", "Phúc"],
        unclaimedPlaceholders: [
            TripMember(id: MemberID("h2"), tripId: tripId, userId: nil, displayName: "Lan", role: .participant),
            TripMember(id: MemberID("h3"), tripId: tripId, userId: nil, displayName: "Phúc", role: .participant),
        ],
        myRequest: nil, alreadyMember: false
    )

    static let pendingRequest = JoinRequest(
        id: JoinRequestID("req"), tripId: tripId, requesterName: "Minh", claimMemberId: MemberID("h2"), claimName: "Lan",
        newDisplayName: nil, createdAt: Date(), status: .pending
    )

    static let choose = JoinTripUiState(phase: .choose, preview: preview, selected: MemberID("h2"))
    static let newName = JoinTripUiState(phase: .choose, preview: preview, newName: "Lan", newNameError: "Tên này đã có trong nhóm")
    static let pending = JoinTripUiState(phase: .pending(pendingRequest), preview: preview)
    static let rejected = JoinTripUiState(phase: .rejected(pendingRequest), preview: preview)
    static let invalid = JoinTripUiState(phase: .invalidLink)
    static let offline = JoinTripUiState(phase: .loadError(offline: true), isOnline: false)
}
