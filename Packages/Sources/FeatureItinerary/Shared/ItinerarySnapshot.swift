import CoreModel
import ItineraryDomain
import TripDomain

/// Everything the itinerary screens read, combined into one snapshot per emission.
struct ItinerarySnapshot: Sendable, Equatable {
    let overview: ItineraryOverview
    /// Every place of the trip incl. budget items (not in `overview.days` timelines).
    let places: [Place]
    let members: [TripMember]
    let rates: [FxRate]

    var trip: Trip { overview.trip }
    var me: TripMember? { members.first(where: \.isMe) }

    func name(of member: MemberID) -> String { members.first { $0.id == member }?.displayName ?? "" }
    func day(_ id: DayID?) -> TripDay? { overview.days.first { $0.id == id }?.day }

    /// Σ estimated costs in base; nil when a rate is missing (FR-MAP-21).
    func totalBase(of place: Place) -> Int64? {
        BudgetCalculator.placeTotalBase(place, base: trip.baseCurrency, rates: rates, activeMembers: overview.activeMemberCount)
    }

    static func observe(_ tripId: TripID, dependencies: ItineraryDependencies) -> AsyncStream<ItinerarySnapshot?> {
        combineLatest(
            dependencies.observeItinerary(tripId),
            dependencies.itinerary.observePlaces(tripId),
            dependencies.members.observeMembers(tripId),
            dependencies.trips.observeFxRates(tripId)
        ).mapStream { overview, places, members, rates in
            overview.map { ItinerarySnapshot(overview: $0, places: places, members: members, rates: rates) }
        }
    }
}

/// Load phase shared by the itinerary screens.
enum LoadPhase: Equatable {
    case loading
    case content
    /// Trip / place not found (deleted or no longer a member).
    case missing
}
