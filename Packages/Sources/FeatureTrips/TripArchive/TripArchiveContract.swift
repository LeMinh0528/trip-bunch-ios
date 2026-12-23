import CoreModel
import Foundation
import TripDomain

struct TripArchiveUiState: Equatable {
    var isLoading = true
    /// Newest archive first (`TripList.archived`).
    var trips: [Trip] = []

    /// Trips by the local year of `archivedAt`, newest year first (order of `trips`).
    var years: [ArchiveYear] {
        var out: [ArchiveYear] = []
        for trip in trips {
            let year = Calendar.current.component(.year, from: trip.archivedAt ?? .distantPast)
            if out.last?.year == year { out[out.count - 1].trips.append(trip) } else { out.append(ArchiveYear(year: year, trips: [trip])) }
        }
        return out
    }
}

struct ArchiveYear: Equatable, Identifiable {
    let year: Int
    var trips: [Trip]
    var id: Int { year }
}

enum TripArchiveIntent {
    case openTrip(TripID)
    case toggleFavorite(Trip)
}

enum TripArchiveUiEffect: Sendable {
    case openTrip(TripID)
    /// The last archived trip left (unarchived elsewhere): back to the list.
    case close
    case error(String)
}
