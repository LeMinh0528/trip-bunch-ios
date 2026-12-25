import DesignSystem
import ItineraryDomain
import MapKit
import SwiftUI

/// "Chỉnh vị trí": the pin stays in the middle, the user drags the map under it. The reverse-geocoded line is only a
/// check and never replaces the typed address. Opened from SCR-007 and from the SCR-038 unlocated sheet.
@available(iOS 17, *)
struct PinPickerView: View {
    let subtitle: String
    let onConfirm: (GeoPoint) -> Void
    let onClose: () -> Void
    @State private var camera: MapCameraPosition
    @State private var center: GeoPoint
    @State private var label: String?

    /// `start`: the current pin; else the middle of the trip's other pins (`around`), else Vietnam.
    init(subtitle: String, start: GeoPoint?, around: [GeoPoint], onConfirm: @escaping (GeoPoint) -> Void,
         onClose: @escaping () -> Void) {
        self.subtitle = subtitle
        self.onConfirm = onConfirm
        self.onClose = onClose
        let middle = around.isEmpty ? nil : GeoPoint(
            lat: around.map(\.lat).reduce(0, +) / Double(around.count), lng: around.map(\.lng).reduce(0, +) / Double(around.count)
        )
        let point = start ?? middle ?? defaultMapCenter
        let meters: Double = start != nil ? 1500 : (middle != nil ? 8000 : 1_500_000)
        _center = State(initialValue: point)
        _camera = State(initialValue: .region(MKCoordinateRegion(center: point.coordinate, latitudinalMeters: meters,
                                                                 longitudinalMeters: meters)))
    }

    var body: some View {
        Map(position: $camera)
            .onMapCameraChange(frequency: .onEnd) { center = GeoPoint($0.region.center) }
            .ignoresSafeArea(edges: .bottom)
            .overlay {
                Image(systemName: "mappin")
                    .font(.system(size: 40, weight: .semibold))
                    .foregroundStyle(AppColor.primary)
                    .shadow(color: .black.opacity(0.28), radius: 2, y: 2)
                    .offset(y: -20) // the symbol's tip, not its middle, on the map centre
                    .allowsHitTesting(false)
            }
            .overlay(alignment: .top) {
                VStack(spacing: Spacing.sm) {
                    HStack(spacing: Spacing.xs) {
                        MapRoundButton(icon: Icon.close, label: tr("action_close"), action: onClose)
                        VStack(alignment: .leading, spacing: 0) {
                            Text(tr("map_picker_title")).typeStyle(.titleSmall).foregroundStyle(AppColor.onSurface)
                            Text(subtitle).typeStyle(.labelSmall).foregroundStyle(AppColor.onSurfaceVariant).lineLimit(1)
                        }
                        .padding(.horizontal, Spacing.lg)
                        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                        .background(AppColor.card, in: Capsule())
                        .elevation(.level2, cornerRadius: 22)
                    }
                    .padding(.horizontal, Spacing.xs)
                    Text(tr("map_picker_hint"))
                        .typeStyle(.labelSmall)
                        .foregroundStyle(AppColor.inverseOnSurface)
                        .padding(.horizontal, Spacing.md)
                        .padding(.vertical, 6)
                        .background(AppColor.inverseSurface, in: Capsule())
                }
            }
            .overlay(alignment: .bottom) {
                VStack(alignment: .leading, spacing: Spacing.md) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(label ?? " ").typeStyle(.titleCard).foregroundStyle(AppColor.onSurface)
                        Text(String(format: "%.4f, %.4f", center.lat, center.lng))
                            .typeStyle(.bodySmall).foregroundStyle(AppColor.onSurfaceVariant)
                    }
                    PrimaryButton(tr("map_picker_confirm")) { onConfirm(center) }
                }
                .padding(Spacing.lg)
                .background(AppColor.card, in: RoundedRectangle(cornerRadius: Radius.sheet))
                .elevation(.level2, cornerRadius: Radius.sheet)
                .padding(.horizontal, Spacing.sm)
                .padding(.bottom, Spacing.lg)
            }
            .task(id: center) { label = await Geocoding.label(center) }
    }
}
