import CoreModel
import Foundation
import ItineraryDomain

/// Chip filter of SCR-038.
enum MapFilter: Hashable {
    case all
    case day(DayID)
    case wishlist
}

/// One place as the map shows it: pin colour from its day, number from the day's timeline.
struct MapStop: Identifiable, Equatable {
    let place: Place
    /// nil ⇒ Wishlist.
    let day: TripDay?
    /// Order among the day's timed places (same as the timeline badge); nil for untimed and Wishlist.
    let number: Int?
    var id: PlaceID { place.id }
    var dayIndex: Int? { day?.index }
}

struct TripMapUiState: Equatable {
    var phase: LoadPhase = .loading
    var snapshot: ItinerarySnapshot?
    var filter: MapFilter = .all
    var selected: PlaceID?
    var isUnlocatedSheetOpen = false
    /// "Đặt ghim" from the unlocated sheet: the pin picker for this place.
    var pinning: PlaceID?

    /// Every place (kind = place) in day order then Wishlist; budget items are money, not places.
    var stops: [MapStop] {
        guard let overview = snapshot?.overview else { return [] }
        var out: [MapStop] = []
        for plan in overview.days {
            var numbers: [PlaceID: Int] = [:]
            for block in plan.timeline.blocks { numbers[block.place.id] = block.number }
            for overflow in plan.timeline.overflows { for item in overflow.places { numbers[item.place.id] = item.number } }
            let timed = plan.timeline.blocks.map(\.place) + plan.timeline.overflows.flatMap { $0.places.map(\.place) }
            var seen: Set<PlaceID> = []
            let ordered = (timed + plan.timeline.untimed).filter { seen.insert($0.id).inserted }
                .sorted { (numbers[$0.id] ?? .max, $0.position) < (numbers[$1.id] ?? .max, $1.position) }
            out += ordered.map { MapStop(place: $0, day: plan.day, number: numbers[$0.id]) }
        }
        out += overview.wishlist.filter { $0.kind == .place }.map { MapStop(place: $0, day: nil, number: nil) }
        return out
    }

    /// Stops of the current filter that have a location.
    var visible: [MapStop] {
        stops.filter { stop in
            guard stop.place.location != nil else { return false }
            switch filter {
            case .all: return true
            case .day(let id): return stop.day?.id == id
            case .wishlist: return stop.day == nil
            }
        }
    }

    var unlocated: [MapStop] { stops.filter { $0.place.location == nil } }
    var locatedCount: Int { stops.count - unlocated.count }
    var selectedStop: MapStop? { stops.first { $0.id == selected } }
    var pinningStop: MapStop? { stops.first { $0.id == pinning } }
    var days: [TripDay] { snapshot?.overview.days.map(\.day) ?? [] }
    var filterDay: TripDay? {
        if case .day(let id) = filter { return days.first { $0.id == id } }
        return nil
    }

    func canPin(_ place: Place) -> Bool {
        guard let trip = snapshot?.trip else { return false }
        return ItineraryPermissions(trip: trip).canEdit(place, me: trip.myMemberId)
    }
}

enum TripMapIntent {
    case setFilter(MapFilter)
    case select(PlaceID?)
    case openPlace(PlaceID)
    case directions(PlaceID)
    case openUnlocated
    case closeUnlocated
    case startPinning(PlaceID)
    case cancelPinning
    case confirmPin(GeoPoint)
    case back
}

enum TripMapUiEffect: Sendable {
    case navigate(ItineraryRoute)
    case openURL(URL)
    case snackbar(String)
    case close
}
