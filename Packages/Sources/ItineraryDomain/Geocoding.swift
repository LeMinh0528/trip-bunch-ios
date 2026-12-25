import CoreLocation

/// Address ↔ coordinate on the device (CLGeocoder): free, no key, no web API. One call per address change.
public enum Geocoding {
    public enum Result: Sendable, Equatable {
        case found(GeoPoint)
        case notFound
        /// No network: try again later ("Sẽ tìm vị trí khi có mạng").
        case offline
    }

    /// First match of the address (an auto pin, `manual == false`).
    public static func locate(_ address: String) async -> Result {
        let text = address.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return .notFound }
        do {
            let placemarks = try await CLGeocoder().geocodeAddressString(text)
            guard let coordinate = placemarks.first?.location?.coordinate else { return .notFound }
            return .found(GeoPoint(lat: coordinate.latitude, lng: coordinate.longitude))
        } catch let error as CLError where error.code == .network {
            return .offline
        } catch {
            return .notFound
        }
    }

    /// "Phường 1, Đà Lạt" under the pin picker; only for checking, never written into the address.
    public static func label(_ point: GeoPoint) async -> String? {
        let placemarks = try? await CLGeocoder().reverseGeocodeLocation(CLLocation(latitude: point.lat, longitude: point.lng))
        guard let mark = placemarks?.first else { return nil }
        let parts = [mark.subLocality ?? mark.name, mark.locality ?? mark.administrativeArea].compactMap { $0 }
        return parts.isEmpty ? nil : parts.joined(separator: ", ")
    }
}
