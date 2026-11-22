import CoreModel

extension PreviewData {
    static func placeDetail(_ id: String, role: MemberRole = .owner, status: TripStatus = .ongoing) -> PlaceDetailUiState {
        var state = PlaceDetailUiState(placeId: PlaceID(id))
        state.snapshot = snapshot(role: role, status: status)
        state.phase = state.place == nil ? .missing : .content
        return state
    }

    static var placeDetailLoading: PlaceDetailUiState { PlaceDetailUiState(placeId: PlaceID("b")) }
    static var placeDetailOwner: PlaceDetailUiState { placeDetail("b") }
    static var placeDetailWishlistParticipant: PlaceDetailUiState { placeDetail("w2", role: .participant) }
    static var placeDetailSettling: PlaceDetailUiState { placeDetail("b", status: .settling) }
    static var placeDetailDeleted: PlaceDetailUiState { placeDetail("gone") }
}
