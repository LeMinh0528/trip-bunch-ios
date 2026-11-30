import CoreModel
import ItineraryDomain
import TripDomain

/// Everything the itinerary screens read (one `ItineraryOverview` per emission) plus the lookups they share.
struct ItinerarySnapshot: Sendable, Equatable {
    let overview: ItineraryOverview

    /// Every place of the trip incl. budget items (not in `overview.days` timelines).
    var places: [Place] { overview.places }
    var members: [TripMember] { overview.members }
    var rates: [FxRate] { overview.rates }
    var trip: Trip { overview.trip }
    var me: TripMember? { members.first(where: \.isMe) }

    func name(of member: MemberID) -> String { members.first { $0.id == member }?.displayName ?? "" }
    func day(_ id: DayID?) -> TripDay? { overview.days.first { $0.id == id }?.day }

    /// Σ estimated costs in base; nil when a rate is missing (FR-MAP-21).
    func totalBase(of place: Place) -> Int64? {
        BudgetCalculator.placeTotalBase(place, base: trip.baseCurrency, rates: rates, activeMembers: overview.activeMemberCount)
    }

    func costSummary(of place: Place) -> PlaceCostSummary {
        BudgetCalculator.costSummary(place, base: trip.baseCurrency, rates: rates, activeMembers: overview.activeMemberCount)
    }

    static func observe(_ tripId: TripID, using observeItinerary: ObserveItineraryUseCase) -> AsyncStream<ItinerarySnapshot?> {
        observeItinerary(tripId).mapStream { overview in
            overview.map(ItinerarySnapshot.init)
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
