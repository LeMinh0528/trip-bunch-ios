import CoreModel
import DesignSystem
import SwiftUI

/// Owner long-press actions on a place (gesture-free alternative to drag-and-drop, SCR-005 §5).
struct PlaceMenuItems: View {
    let placeId: PlaceID
    let hasTime: Bool
    let onIntent: (ItineraryIntent) -> Void

    var body: some View {
        Button { onIntent(.requestSetTime(placeId)) } label: { Label(tr("iti_set_time"), systemImage: Icon.clock) }
        if hasTime {
            Button { onIntent(.clearTime(placeId)) } label: { Label(tr("iti_clear_time"), systemImage: Icon.close) }
        }
        Button { onIntent(.requestMoveDay(placeId)) } label: { Label(tr("iti_move_to_day"), systemImage: Icon.calendar) }
        Button { onIntent(.moveToWishlist(placeId)) } label: { Label(tr("iti_move_to_wishlist"), systemImage: Icon.heart) }
    }
}
