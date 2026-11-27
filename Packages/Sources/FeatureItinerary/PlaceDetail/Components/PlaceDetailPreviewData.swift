import CoreModel

extension PreviewData {
    static func placeDetail(
        _ id: String, role: MemberRole = .owner, status: TripStatus = .ongoing, hasDates: Bool = true
    ) -> PlaceDetailUiState {
        var state = PlaceDetailUiState(placeId: PlaceID(id))
        state.snapshot = snapshot(role: role, status: status, hasDates: hasDates)
        state.phase = state.place == nil ? .missing : .content
        return state
    }

    static var placeDetailLoading: PlaceDetailUiState { PlaceDetailUiState(placeId: PlaceID("b")) }
    static var placeDetailOwner: PlaceDetailUiState { placeDetail("b") }
    static var placeDetailWishlistParticipant: PlaceDetailUiState { placeDetail("w2", role: .participant) }
    static var placeDetailWishlistOwner: PlaceDetailUiState { placeDetail("w2") }
    static var placeDetailDaySheet: PlaceDetailUiState {
        var state = placeDetail("w2")
        state.dayPicker = .schedule
        return state
    }
    static var placeDetailNoDates: PlaceDetailUiState {
        var state = placeDetail("w2", hasDates: false)
        state.dayPicker = .schedule
        return state
    }
    static var placeDetailSettling: PlaceDetailUiState { placeDetail("b", status: .settling) }
    static var placeDetailDeleted: PlaceDetailUiState { placeDetail("gone") }
}
