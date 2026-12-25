import DesignSystem
import ItineraryDomain
import MapKit
import SwiftUI

/// Under "Địa chỉ" (SCR-007): the pin found from the address, or "not found" with "Đặt ghim". The map preview and
/// the pin picker need iOS 17; on iOS 16 only the status line shows.
struct LocationSection: View {
    let state: PlaceFormUiState
    let onIntent: (PlaceFormIntent) -> Void

    var body: some View {
        if #available(iOS 17, *) {
            preview
                .fullScreenCover(isPresented: Binding(get: { state.isPinPickerOpen }, set: { if !$0 { onIntent(.closePinPicker) } })) {
                    PinPickerView(
                        subtitle: state.name.isEmpty ? state.address : state.name, start: state.location,
                        around: state.places.compactMap(\.location),
                        onConfirm: { onIntent(.pickPin($0)) }, onClose: { onIntent(.closePinPicker) }
                    )
                }
        }
        status
    }

    @available(iOS 17, *)
    @ViewBuilder private var preview: some View {
        let shape = RoundedRectangle(cornerRadius: Radius.card)
        switch state.geoStatus {
        case .found:
            if let point = state.location {
                Map(initialPosition: .region(MKCoordinateRegion(center: point.coordinate, latitudinalMeters: 1200, longitudinalMeters: 1200)),
                    interactionModes: []) {
                    Marker(state.name, coordinate: point.coordinate).tint(AppColor.primary)
                }
                .id(point) // re-centre when the pin moves
                .frame(height: 128)
                .clipShape(shape)
                .overlay(shape.strokeBorder(AppColor.outlineVariant, lineWidth: 1))
                .overlay(alignment: .bottomTrailing) { pinButton(tr("map_edit_pin")) }
            }
        case .notFound:
            Text(tr("map_geo_not_found"))
                .typeStyle(.bodySmall)
                .foregroundStyle(AppColor.onSurfaceVariant)
                .multilineTextAlignment(.center)
                .padding(.horizontal, Spacing.lg)
                .frame(maxWidth: .infinity, minHeight: 128)
                .background(AppColor.surfaceContainerLow, in: shape)
                .overlay(shape.strokeBorder(AppColor.outlineVariant, style: StrokeStyle(lineWidth: 1, dash: [5, 4])))
                .overlay(alignment: .bottomTrailing) { pinButton(tr("map_drop_pin")) }
        case .idle, .searching, .offline:
            EmptyView()
        }
    }

    @available(iOS 17, *)
    private func pinButton(_ title: String) -> some View {
        SmallButton(title, icon: Icon.pinEdit, kind: .secondary) { onIntent(.openPinPicker) }
            .background(AppColor.card, in: Capsule())
            .padding(Spacing.sm)
    }

    @ViewBuilder private var status: some View {
        let hasAddress = !state.address.trimmingCharacters(in: .whitespaces).isEmpty
        switch state.geoStatus {
        case .searching:
            HStack(spacing: Spacing.sm) {
                ProgressView().controlSize(.small)
                Text(tr("map_geo_searching")).typeStyle(.bodySmall).foregroundStyle(AppColor.onSurfaceVariant)
            }
        case .found:
            Label(tr("map_geo_found"), systemImage: Icon.checkCircle)
                .typeStyle(.bodySmall).foregroundStyle(AppColor.onSurfaceVariant)
            if state.isPinManual && hasAddress { TextButton(tr("map_geo_retry"), icon: Icon.retry) { onIntent(.relocate) } }
        case .notFound:
            Label(tr("map_geo_not_found_hint"), systemImage: Icon.info)
                .typeStyle(.bodySmall).foregroundStyle(AppColor.onSurfaceVariant)
        case .offline:
            Label(tr("map_geo_offline"), systemImage: Icon.info)
                .typeStyle(.bodySmall).foregroundStyle(AppColor.onSurfaceVariant)
        case .idle:
            // An address saved before pins existed: offer the lookup instead of running it unasked.
            if hasAddress { TextButton(tr("map_geo_retry"), icon: Icon.retry) { onIntent(.relocate) } }
        }
    }
}
