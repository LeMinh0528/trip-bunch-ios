import CoreLocation
import CoreModel
import DesignSystem
import ItineraryDomain
import MapKit
import SwiftUI

extension GeoPoint {
    var coordinate: CLLocationCoordinate2D { CLLocationCoordinate2D(latitude: lat, longitude: lng) }
    init(_ coordinate: CLLocationCoordinate2D) { self.init(lat: coordinate.latitude, lng: coordinate.longitude) }
}

/// Pin colours (SCR-038): day n takes the n-th identity hue (the "-on" ink), Wishlist is outline grey.
/// Same order as Android's DAY_PIN_COLORS: teal, rose (token `.violet`, 0x8E2B4D), ochre (`.amber`), green, blue,
/// rust (`.coral`), taupe (`.pink`); the token names are older than their colours.
enum MapHue {
    private static let days: [Hue] = [.teal, .violet, .amber, .green, .blue, .coral, .pink]

    static func day(_ index: Int) -> Hue { days[(max(index, 1) - 1) % days.count] }
    static func fill(dayIndex: Int?) -> Color { dayIndex.map { day($0).on } ?? AppColor.outline }
    static func ink(dayIndex: Int?) -> Color { dayIndex.map { day($0).container } ?? AppColor.card }
}

@available(iOS 17, *)
/// Drop-shaped pin with the day order number (or a heart for the Wishlist); the tip sits on the coordinate.
struct MapPinView: View {
    let dayIndex: Int?
    let number: Int?
    var isSelected = false

    var body: some View {
        let size: CGFloat = isSelected ? 40 : (dayIndex == nil ? 22 : 30)
        ZStack {
            UnevenRoundedRectangle(topLeadingRadius: size / 2, bottomLeadingRadius: size / 2, bottomTrailingRadius: 2,
                                   topTrailingRadius: size / 2)
                .fill(MapHue.fill(dayIndex: dayIndex))
                .overlay(UnevenRoundedRectangle(topLeadingRadius: size / 2, bottomLeadingRadius: size / 2,
                                                bottomTrailingRadius: 2, topTrailingRadius: size / 2)
                    .strokeBorder(Color.white, lineWidth: isSelected ? 3 : 2))
                .rotationEffect(.degrees(45))
                .frame(width: size, height: size)
            Group {
                if let number {
                    Text(String(number)).font(.system(size: isSelected ? 16 : 12, weight: .bold))
                } else if dayIndex == nil {
                    Image(systemName: Icon.heartFilled).font(.system(size: size * 0.45))
                }
            }
            .foregroundStyle(MapHue.ink(dayIndex: dayIndex))
        }
        .frame(width: size, height: size)
        .shadow(color: .black.opacity(0.28), radius: 2, y: 2)
        // Shown with anchor `.bottom`: the rotated drop's tip pokes ~0.21 × size below the frame, lift it onto the spot.
        .offset(y: -size * 0.21)
    }
}

/// Round white button floating on the map (back, close, fit all).
struct MapRoundButton: View {
    let icon: String
    let label: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: ComponentSize.iconSmall))
                .foregroundStyle(AppColor.onSurface)
                .frame(width: 44, height: 44)
                .background(AppColor.card, in: Circle())
                .elevation(.level2, cornerRadius: 22)
        }
        .buttonStyle(.plain)
        .frame(minWidth: TouchTarget.minimum, minHeight: TouchTarget.minimum)
        .accessibilityLabel(label)
    }
}

/// Number badge of the map cards and the unlocated list (same colours as the pin).
struct MapBadge: View {
    let dayIndex: Int?
    let number: Int?
    var size: CGFloat = 28

    var body: some View {
        ZStack {
            Circle().fill(MapHue.fill(dayIndex: dayIndex))
            if let number {
                Text(String(number)).font(.system(size: size * 0.45, weight: .bold))
            } else if dayIndex == nil {
                Image(systemName: Icon.heartFilled).font(.system(size: size * 0.45))
            } else {
                Image(systemName: Icon.pin).font(.system(size: size * 0.45))
            }
        }
        .foregroundStyle(MapHue.ink(dayIndex: dayIndex))
        .frame(width: size, height: size)
    }
}

/// How many earlier stops sit on the same spot (≈1 m), per stop: the pin is nudged by that many steps so each
/// stays tappable (display only; the stored location is unchanged).
func stackIndexes(_ stops: [MapStop]) -> [PlaceID: Int] {
    var out: [PlaceID: Int] = [:]
    var seen: [GeoPoint] = []
    for stop in stops {
        guard let p = stop.place.location else { continue }
        out[stop.id] = seen.filter { abs($0.lat - p.lat) < 1e-5 && abs($0.lng - p.lng) < 1e-5 }.count
        seen.append(p)
    }
    return out
}

/// Where a map with nothing on it opens: Vietnam.
let defaultMapCenter = GeoPoint(lat: 16.0, lng: 106.0)
