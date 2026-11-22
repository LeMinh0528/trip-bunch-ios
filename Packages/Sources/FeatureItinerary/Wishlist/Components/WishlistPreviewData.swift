import CoreModel

extension PreviewData {
    static func wishlist(role: MemberRole = .owner, selecting: Bool = false, empty: Bool = false) -> WishlistUiState {
        var state = WishlistUiState()
        state.snapshot = snapshot(role: role, places: empty ? [] : places)
        state.phase = .content
        state.isSelecting = selecting
        state.selected = selecting ? [PlaceID("w2")] : []
        state.isScheduledExpanded = true
        return state
    }

    static var wishlistLoading: WishlistUiState { WishlistUiState() }
    static var wishlistOwner: WishlistUiState { wishlist() }
    static var wishlistParticipant: WishlistUiState { wishlist(role: .participant) }
    static var wishlistSelecting: WishlistUiState { wishlist(selecting: true) }
    static var wishlistEmpty: WishlistUiState { wishlist(empty: true) }
}
