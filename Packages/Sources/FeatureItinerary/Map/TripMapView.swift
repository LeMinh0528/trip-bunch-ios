import CoreModel
import CoreModelUI
import DesignSystem
import ItineraryDomain
import MapKit
import SwiftUI

/// SCR-038 entry: full-screen cover, own floating back button (no navigation bar).
@available(iOS 17, *)
struct TripMapView: View {
    @StateObject private var viewModel: TripMapViewModel
    let navigation: ItineraryNavigation
    @State private var snackbar: SnackbarMessage?
    @Environment(\.openURL) private var openURL

    init(viewModel: @autoclosure @escaping () -> TripMapViewModel, navigation: ItineraryNavigation) {
        _viewModel = StateObject(wrappedValue: viewModel())
        self.navigation = navigation
    }

    var body: some View {
        TripMapScreen(state: viewModel.state, onIntent: viewModel.send)
            .snackbar($snackbar)
            .toolbar(.hidden, for: .navigationBar)
            .task { await viewModel.observe() }
            .task {
                for await effect in viewModel.effects.stream() {
                    switch effect {
                    case .navigate(let route): navigation.open(route)
                    case .openURL(let url):
                        openURL(url) { accepted in if !accepted { snackbar = SnackbarMessage(tr("plc_err_open_map"), style: .error) } }
                    case .snackbar(let text): snackbar = SnackbarMessage(text, style: .error)
                    case .close: navigation.close()
                    }
                }
            }
    }
}

@available(iOS 17, *)
struct TripMapScreen: View {
    let state: TripMapUiState
    let onIntent: (TripMapIntent) -> Void
    @State private var camera: MapCameraPosition = .automatic
    @State private var distance: Double = 6000

    var body: some View {
        Map(position: $camera) {
            if state.filterDay != nil, state.visible.count > 1 {
                MapPolyline(coordinates: state.visible.filter { $0.number != nil }.compactMap { $0.place.location?.coordinate })
                    .stroke(MapHue.fill(dayIndex: state.filterDay?.index),
                            style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round, dash: [2, 6]))
            }
            let stacked = stackIndexes(state.visible)
            ForEach(state.visible) { stop in
                if let location = stop.place.location {
                    Annotation(stop.place.name, coordinate: location.coordinate, anchor: .bottom) {
                        let step = CGFloat(stacked[stop.id] ?? 0)
                        Button { onIntent(.select(stop.id)) } label: {
                            MapPinView(dayIndex: stop.dayIndex, number: stop.number, isSelected: stop.id == state.selected)
                        }
                        .buttonStyle(.plain)
                        .offset(x: step * 14, y: -step * 6) // same spot: fan out so each pin stays tappable
                        .accessibilityLabel(stop.place.name)
                    }
                    .annotationTitles(.hidden)
                }
            }
        }
        .mapControls { MapCompass() }
        // "Tất cả" / "Muốn đi": a tap on empty map closes the pin card (pins are buttons and take their own taps).
        .onTapGesture { if state.filterDay == nil, state.selected != nil { onIntent(.select(nil)) } }
        .onMapCameraChange(frequency: .onEnd) { distance = $0.camera.distance }
        .ignoresSafeArea(edges: .bottom)
        .overlay(alignment: .top) { header }
        .overlay(alignment: .bottom) { footer }
        // A day with nothing on the map keeps the current frame (SCR-038 "Ngày X chưa có điểm nào").
        .onChange(of: state.filter) { if !state.visible.isEmpty { camera = .automatic } }
        .onChange(of: state.selected) {
            // Day pager: follow the card; elsewhere a tapped pin stays where it is.
            if state.filterDay != nil, let point = state.selectedStop?.place.location {
                withAnimation { camera = .camera(MapCamera(centerCoordinate: point.coordinate, distance: distance)) }
            }
        }
        .sheet(isPresented: Binding(get: { state.isUnlocatedSheetOpen }, set: { if !$0 { onIntent(.closeUnlocated) } })) {
            UnlocatedSheet(state: state, onIntent: onIntent).fullHeightSheet()
        }
        .fullScreenCover(item: Binding(get: { state.pinningStop }, set: { if $0 == nil { onIntent(.cancelPinning) } })) { stop in
            PinPickerView(
                subtitle: stop.place.name, start: nil, around: state.stops.compactMap(\.place.location),
                onConfirm: { onIntent(.confirmPin($0)) }, onClose: { onIntent(.cancelPinning) }
            )
        }
    }

    // MARK: Header: back, title pill, filter chips

    private var header: some View {
        VStack(alignment: .leading, spacing: Spacing.sm) {
            HStack(spacing: Spacing.xs) {
                MapRoundButton(icon: Icon.back, label: tr("action_back")) { onIntent(.back) }
                MapTitlePill(title: state.snapshot?.trip.title ?? tr("map_title"), subtitle: subtitle)
            }
            .padding(.horizontal, Spacing.xs)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    MapFilterChip(title: tr("map_filter_all"), dayIndex: nil, showsDot: false, isSelected: state.filter == .all) {
                        onIntent(.setFilter(.all))
                    }
                    ForEach(state.days) { day in
                        MapFilterChip(title: tr("map_filter_day", ["n": String(day.index)]), dayIndex: day.index,
                                      isSelected: state.filter == .day(day.id)) { onIntent(.setFilter(.day(day.id))) }
                    }
                    MapFilterChip(title: tr("map_filter_wishlist"), dayIndex: nil, isSelected: state.filter == .wishlist) {
                        onIntent(.setFilter(.wishlist))
                    }
                }
                .padding(.horizontal, Spacing.sm)
                .padding(.vertical, Spacing.xs)
            }
        }
    }

    private var subtitle: String {
        if let day = state.filterDay {
            return tr("map_day_subtitle", [
                "n": String(day.index), "date": "\(DateText.weekdayShort(day.date)) \(DateText.dayMonth(day.date))",
                "count": String(state.visible.count),
            ])
        }
        return tr("map_points_count", ["n": String(state.filter == .all ? state.locatedCount : state.visible.count)])
    }

    // MARK: Footer: fit button + day pager / tapped pin card / unlocated note

    private var footer: some View {
        VStack(alignment: .trailing, spacing: Spacing.sm) {
            if !state.visible.isEmpty {
                MapRoundButton(icon: Icon.fitAll, label: tr("map_fit_all")) { camera = .automatic }
                    .padding(.trailing, Spacing.xs)
            }
            if let day = state.filterDay {
                if state.visible.isEmpty {
                    MapNote(icon: Icon.pinMissing, title: tr("map_day_empty", ["n": String(day.index)]), detail: nil)
                        .padding(.horizontal, Spacing.sm)
                } else {
                    DayPager(state: state, onIntent: onIntent)
                }
            } else if let stop = state.selectedStop {
                StopCard(stop: stop, onIntent: onIntent)
            } else if !state.unlocated.isEmpty {
                Button { onIntent(.openUnlocated) } label: {
                    MapNote(
                        icon: Icon.pinMissing, title: tr("map_unlocated_count", ["n": String(state.unlocated.count)]),
                        detail: ItineraryText.dotted(state.unlocated.prefix(2).map(\.place.name)), showsChevron: true
                    )
                }
                .buttonStyle(.plain)
                .padding(.horizontal, Spacing.sm)
            }
        }
        .padding(.bottom, Spacing.lg)
    }
}

// MARK: Pieces

@available(iOS 17, *)
private struct MapTitlePill: View {
    let title: String
    let subtitle: String

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(title).typeStyle(.titleSmall).foregroundStyle(AppColor.onSurface).lineLimit(1)
            Text(subtitle).typeStyle(.labelSmall).foregroundStyle(AppColor.onSurfaceVariant).lineLimit(1)
        }
        .padding(.horizontal, Spacing.lg)
        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
        .background(AppColor.card, in: Capsule())
        .elevation(.level2, cornerRadius: 22)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }
}

/// White pill on the map with the pin colour dot; selected = primary.
@available(iOS 17, *)
private struct MapFilterChip: View {
    let title: String
    let dayIndex: Int?
    var showsDot = true
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                if showsDot {
                    Circle().fill(MapHue.fill(dayIndex: dayIndex)).frame(width: 10, height: 10)
                        .overlay { if isSelected { Circle().strokeBorder(Color.white, lineWidth: 2).padding(-2) } }
                }
                Text(title).typeStyle(.labelMedium).lineLimit(1)
            }
            .padding(.horizontal, Spacing.md)
            .frame(height: ComponentSize.chip)
            .foregroundStyle(isSelected ? AppColor.onPrimary : AppColor.onSurface)
            .background(isSelected ? AppColor.primary : AppColor.card, in: Capsule())
            .elevation(.small, cornerRadius: ComponentSize.chip / 2)
            .frame(minHeight: TouchTarget.minimum)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

/// Floating note: icon tile, bold line, optional detail.
@available(iOS 17, *)
private struct MapNote: View {
    let icon: String
    let title: String
    let detail: String?
    var showsChevron = false

    var body: some View {
        HStack(spacing: Spacing.md) {
            Image(systemName: icon)
                .font(.system(size: ComponentSize.iconSmall))
                .foregroundStyle(AppColor.onWarningContainer)
                .frame(width: 36, height: 36)
                .background(AppColor.warningContainer, in: Circle())
            VStack(alignment: .leading, spacing: 0) {
                Text(title).typeStyle(.labelLarge).foregroundStyle(AppColor.onSurface)
                if let detail { Text(detail).typeStyle(.bodySmall).foregroundStyle(AppColor.onSurfaceVariant).lineLimit(1) }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if showsChevron { Image(systemName: Icon.chevronRight).foregroundStyle(AppColor.onSurfaceVariant) }
        }
        .padding(Spacing.md)
        .background(AppColor.card, in: RoundedRectangle(cornerRadius: Radius.card))
        .elevation(.level2, cornerRadius: Radius.card)
    }
}

/// "Ngày 2 · 09:00–12:00 · Tham quan".
@MainActor
private func stopDetail(_ stop: MapStop) -> String {
    var parts: [String] = []
    if let day = stop.day { parts.append(ItineraryText.dayTitle(day)) } else { parts.append(tr("map_filter_wishlist")) }
    if let start = stop.place.startMinute {
        let end = min(stop.place.endMinute ?? start, 24 * 60)
        parts.append(end > start
            ? tr("common_date_range", ["start": DateText.clock(minutes: start), "end": DateText.clock(minutes: end)])
            : DateText.clock(minutes: start))
    }
    parts.append(stop.place.category.label)
    return ItineraryText.dotted(parts)
}

/// Day filter: one card per place, swiped in order; the visible card selects its pin.
@available(iOS 17, *)
private struct DayPager: View {
    let state: TripMapUiState
    let onIntent: (TripMapIntent) -> Void

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            LazyHStack(spacing: Spacing.sm) {
                ForEach(state.visible) { stop in
                    Button { onIntent(.openPlace(stop.id)) } label: {
                        HStack(alignment: .top, spacing: Spacing.md) {
                            MapBadge(dayIndex: stop.dayIndex, number: stop.number)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(stop.place.name).typeStyle(.labelLarge).foregroundStyle(AppColor.onSurface).lineLimit(1)
                                Text(stopDetail(stop)).typeStyle(.bodySmall).foregroundStyle(AppColor.onSurfaceVariant).lineLimit(2)
                            }
                            Spacer(minLength: 0)
                        }
                        .padding(Spacing.md)
                        .frame(width: 260, alignment: .leading)
                        .background(AppColor.card, in: RoundedRectangle(cornerRadius: Radius.card))
                        .overlay {
                            if stop.id == state.selected {
                                RoundedRectangle(cornerRadius: Radius.card).strokeBorder(AppColor.primary, lineWidth: 1.5)
                            }
                        }
                        .elevation(.level2, cornerRadius: Radius.card)
                    }
                    .buttonStyle(.plain)
                    .id(stop.id)
                }
            }
            .scrollTargetLayout()
            .padding(.vertical, Spacing.xs)
        }
        .contentMargins(.horizontal, Spacing.sm, for: .scrollContent)
        .scrollTargetBehavior(.viewAligned)
        .scrollPosition(id: Binding(get: { state.selected }, set: { onIntent(.select($0)) }))
    }
}

/// "Tất cả": the tapped pin's card with "Chỉ đường" and "Xem chi tiết".
@available(iOS 17, *)
private struct StopCard: View {
    let stop: MapStop
    let onIntent: (TripMapIntent) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.md) {
            HStack(alignment: .top, spacing: Spacing.md) {
                MapBadge(dayIndex: stop.dayIndex, number: stop.number, size: 40)
                VStack(alignment: .leading, spacing: 2) {
                    Text(stop.place.name).typeStyle(.titleCard).foregroundStyle(AppColor.onSurface)
                    Text(stopDetail(stop)).typeStyle(.bodySmall).foregroundStyle(AppColor.onSurfaceVariant)
                    if let address = stop.place.address {
                        Text(address).typeStyle(.bodySmall).foregroundStyle(AppColor.onSurfaceVariant)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                IconButton(Icon.close, accessibilityLabel: tr("action_close")) { onIntent(.select(nil)) }
                    .padding(.top, -Spacing.md)
                    .padding(.trailing, -Spacing.md)
            }
            HStack(spacing: Spacing.sm) {
                GhostButton(tr("map_directions"), icon: Icon.directions) { onIntent(.directions(stop.id)) }
                PrimaryButton(tr("map_view_detail")) { onIntent(.openPlace(stop.id)) }
            }
        }
        .padding(Spacing.lg)
        .background(AppColor.card, in: RoundedRectangle(cornerRadius: Radius.sheet))
        .elevation(.level2, cornerRadius: Radius.sheet)
        .padding(.horizontal, Spacing.sm)
    }
}

/// "N điểm chưa có vị trí": places without a location; "Đặt ghim" for those the user may edit.
@available(iOS 17, *)
private struct UnlocatedSheet: View {
    let state: TripMapUiState
    let onIntent: (TripMapIntent) -> Void

    var body: some View {
        SheetScaffold(tr("map_unlocated_count", ["n": String(state.unlocated.count)]), onClose: { onIntent(.closeUnlocated) }) {
            Text(tr("map_unlocated_hint")).typeStyle(.bodySmall).foregroundStyle(AppColor.onSurfaceVariant)
            GroupedSection(isFlat: true) {
                ForEach(Array(state.unlocated.enumerated()), id: \.element.id) { index, stop in
                    if index > 0 { RowDivider() }
                    HStack(spacing: Spacing.md) {
                        MapBadge(dayIndex: stop.dayIndex, number: stop.number)
                        VStack(alignment: .leading, spacing: 0) {
                            Text(stop.place.name).typeStyle(.bodyMedium).foregroundStyle(AppColor.onSurface)
                            Text(ItineraryText.dot(
                                stop.day.map(ItineraryText.dayTitle) ?? tr("map_filter_wishlist"),
                                stop.place.address ?? tr("map_no_address")
                            ))
                            .typeStyle(.bodySmall).foregroundStyle(AppColor.onSurfaceVariant)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        if state.canPin(stop.place) {
                            SmallButton(tr("map_drop_pin"), kind: .ghost) { onIntent(.startPinning(stop.id)) }
                        }
                    }
                    .frame(minHeight: ComponentSize.listItemOneLine)
                }
            }
        }
    }
}
