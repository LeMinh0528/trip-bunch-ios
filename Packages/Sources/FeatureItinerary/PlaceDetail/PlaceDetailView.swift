import CoreModel
import CoreModelUI
import DesignSystem
import ItineraryDomain
import SwiftUI

/// SCR-006 entry.
struct PlaceDetailView: View {
    @StateObject private var viewModel: PlaceDetailViewModel
    let navigation: ItineraryNavigation
    @State private var snackbar: SnackbarMessage?
    @Environment(\.openURL) private var openURL

    init(viewModel: @autoclosure @escaping () -> PlaceDetailViewModel, navigation: ItineraryNavigation) {
        _viewModel = StateObject(wrappedValue: viewModel())
        self.navigation = navigation
    }

    var body: some View {
        PlaceDetailScreen(state: viewModel.state, onIntent: viewModel.send)
            .snackbar($snackbar)
            .task { await viewModel.observe() }
            .task {
                for await effect in viewModel.effects.stream() {
                    switch effect {
                    case .navigate(let route): navigation.open(route)
                    case .openURL(let url, let isMap):
                        openURL(url) { accepted in if !accepted { viewModel.send(.openFailed(map: isMap)) } }
                    case .openSyncStatus(let trip): navigation.openSyncStatus(trip)
                    case .openTripEdit(let trip): navigation.openTripEdit(trip) { viewModel.send(.tripEditClosed) }
                    case .close: navigation.close()
                    case .moved(let text, let trip, let day):
                        snackbar = SnackbarMessage(text, actionTitle: tr("wsh_moved_view")) { navigation.open(.tab(trip, day: day)) }
                    case .snackbar(let text): snackbar = SnackbarMessage(text, style: .error)
                    }
                }
            }
    }
}

struct PlaceDetailScreen: View {
    let state: PlaceDetailUiState
    let onIntent: (PlaceDetailIntent) -> Void

    var body: some View {
        Group {
            switch state.phase {
            case .loading: LoadingState().frame(maxHeight: .infinity, alignment: .top).contentTray()
            case .missing:
                ErrorState(title: tr("plc_err_deleted_title"), message: tr("plc_err_deleted_body"),
                           retryTitle: tr("action_back")) { onIntent(.back) }
                    .frame(maxWidth: .infinity, maxHeight: .infinity).contentTray()
            case .content:
                if let place = state.place, let snapshot = state.snapshot { content(place, snapshot) }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(AppColor.headerBand.ignoresSafeArea())
        .topBar(state.place?.name ?? "")
        .toolbar { ToolbarItemGroup(placement: .navigationBarTrailing) { toolbarItems } }
        .tripDialog(isPresented: Binding(get: { state.isConfirmingDelete }, set: { if !$0 { onIntent(.cancelDelete) } })) {
            TripDialog(
                kind: .danger, icon: Icon.delete, title: tr("plc_delete_confirm_title", ["name": state.place?.name ?? ""]),
                message: deleteMessage,
                primary: .init(tr("plc_delete"), isDestructive: true) { onIntent(.confirmDelete) },
                cancel: .init(tr("action_cancel")) { onIntent(.cancelDelete) }
            )
        }
        .sheet(
            isPresented: Binding(get: { state.dayPicker != nil }, set: { if !$0 { onIntent(.dismissDayPicker) } }),
            onDismiss: { onIntent(.dayPickerDismissed) }
        ) {
            DayPickerSheet(
                title: tr(state.dayPicker == .schedule ? "wsh_pick_day_single" : "plc_move_to_day"),
                options: (state.snapshot?.overview.days ?? []).map { .init(day: $0.day, placeCount: $0.timeline.placeCount) },
                initial: state.place?.dayId, hint: state.dayPicker == .schedule ? scheduleHint : nil,
                confirmTitle: { tr("wsh_pick_day_confirm", ["k": String($0.index)]) },
                onConfirm: { onIntent(.pickDay($0)) }, onClose: { onIntent(.dismissDayPicker) },
                onSetDates: { onIntent(.setDates) }
            )
        }
    }

    /// "Vào lúc 18:00 – 20:00 của ngày đó." when the item has a start time, else the "Chưa xếp giờ" sentence.
    private var scheduleHint: String {
        guard let place = state.place, let start = place.startMinute else { return tr("wsh_pick_day_hint", ["n": "1"]) }
        return tr("wsh_pick_day_hint_timed", ["start": DateText.clock(minutes: start), "end": DateText.clock(minutes: Self.end(place))])
    }

    /// What the delete takes with it: the Wishlist votes, or the day it leaves.
    private var deleteMessage: String {
        guard let place = state.place else { return "" }
        guard let day = state.snapshot?.day(place.dayId) else {
            return tr("plc_delete_confirm_wishlist", ["n": String(place.voterIds.count)])
        }
        return tr("plc_delete_confirm_day", ["day": String(day.index)])
    }

    /// End of a timed place; a Wishlist item without a duration counts the form default (1 giờ).
    static func end(_ place: Place) -> Int { min((place.startMinute ?? 0) + (place.durationMinutes ?? 60), 1440) }

    @ViewBuilder private var toolbarItems: some View {
        if state.canEdit {
            TopBarIconButton(Icon.edit, accessibilityLabel: tr("plc_edit")) { onIntent(.edit) }
        }
        // Wishlist item (2026-12-07): no ⋯, "Đưa vào lịch trình" is the footer, so the trash sits in the top bar.
        if state.place?.isWishlist == true {
            if state.canDelete {
                TopBarIconButton(Icon.delete, accessibilityLabel: tr("plc_delete")) { onIntent(.requestDelete) }
            }
        } else if state.canMoveDay || state.canDelete {
            OverflowMenuButton(items: menuItems)
        }
    }

    private var menuItems: [OverflowMenuItem] {
        var items: [OverflowMenuItem] = []
        if state.canMoveDay {
            items.append(OverflowMenuItem(icon: Icon.calendar, title: tr("plc_move_to_day")) { onIntent(.requestMoveDay) })
        }
        if state.canDelete {
            items.append(OverflowMenuItem(icon: Icon.delete, title: tr("plc_delete"), isDestructive: true) { onIntent(.requestDelete) })
        }
        return items
    }

    private func content(_ place: Place, _ snapshot: ItinerarySnapshot) -> some View {
        VStack(spacing: 0) {
            details(place, snapshot)
            // wireframe SCR-006 Wishlist: "Đưa vào lịch trình" sticks to the bottom (Owner only).
            if place.isWishlist && state.canSchedule {
                StickyFooter {
                    PrimaryButton(tr("plc_move_to_itinerary"), icon: Icon.calendarAdd) { onIntent(.requestSchedule) }
                }
            }
        }
    }

    private func details(_ place: Place, _ snapshot: ItinerarySnapshot) -> some View {
        ScreenBody {
            HStack(spacing: Spacing.sm) {
                CategoryThumb(place.category)
                Tag(place.category.label)
                if place.isWishlist { Tag(tr("plc_wishlist"), icon: Icon.heart) }
                Button { onIntent(.openSyncStatus) } label: { SyncBadge(place.syncStatus) }.buttonStyle(.plain)
            }
            GroupedSection {
                ListRow(title: timeText(place, snapshot), subtitle: place.isWishlist ? tr("plc_no_day") : nil, leadingIcon: Icon.clock)
                if let address = place.address {
                    RowDivider()
                    AddressRow(address: address) { onIntent(.openMap) }
                }
            }
            if let summary = state.costSummary {
                PlaceCostsCard(place: place, summary: summary)
            }
            // Note and link are separate cards.
            if let note = place.note { Card { Text(note).typeStyle(.bodyMedium) } }
            if let url = place.url {
                Card {
                    Button { onIntent(.openLink) } label: {
                        HStack(spacing: Spacing.sm) {
                            Image(systemName: Icon.link).accessibilityHidden(true)
                            Text(url.host ?? url.absoluteString).underline().lineLimit(1)
                            Spacer(minLength: 0)
                            Image(systemName: Icon.arrowUpRight).accessibilityHidden(true)
                        }
                        .typeStyle(.labelLarge).foregroundStyle(AppColor.primary)
                    }
                    .buttonStyle(.plain)
                    .accessibilityHint(tr("psr_field_url"))
                }
            }
            if place.isWishlist { WishlistActions(state: state, place: place, snapshot: snapshot, onIntent: onIntent) }
            if !place.isWishlist && place.fromWishlist {
                Text(tr("plc_from_wishlist", ["name": snapshot.name(of: place.createdBy), "n": String(place.voterIds.count)]))
                    .typeStyle(.bodySmall).foregroundStyle(AppColor.onSurfaceVariant)
            }
            HStack(spacing: Spacing.md) {
                MemberAvatar(name: snapshot.name(of: place.createdBy), seed: place.createdBy.rawValue)
                Text(tr("plc_added_by", [
                    "name": snapshot.name(of: place.createdBy),
                    "time": DateText.dayMonthTime(place.createdAt, timeZone: snapshot.trip.timeZone),
                ]))
                .typeStyle(.bodySmall).foregroundStyle(AppColor.onSurfaceVariant)
            }
        }
    }

    private func timeText(_ place: Place, _ snapshot: ItinerarySnapshot) -> String {
        guard let day = snapshot.day(place.dayId) else {
            // Wishlist: "18:00 – 20:00 (2 giờ)" / "Chưa có giờ · 2 giờ" over "Chưa có ngày".
            let duration = ItineraryText.duration(place.durationMinutes ?? 60)
            guard let start = place.startMinute else { return tr("plc_time_untimed_no_day", ["duration": duration]) }
            return tr("plc_time_range_no_day", [
                "start": DateText.clock(minutes: start), "end": DateText.clock(minutes: Self.end(place)), "duration": duration,
            ])
        }
        guard let start = place.startMinute else { return tr("plc_time_row_untimed", ["n": String(day.index)]) }
        let duration = place.durationMinutes ?? 0
        return tr("plc_time_row", [
            "n": String(day.index), "start": DateText.clock(minutes: start), "end": DateText.clock(minutes: min(start + duration, 1440)),
            "duration": place.durationMinutes.map(ItineraryText.duration) ?? tr("iti_no_duration"),
        ])
    }
}

/// Address with "Mở bản đồ" under it (wireframe 04 SCR-006).
private struct AddressRow: View {
    let address: String
    let onOpenMap: () -> Void

    var body: some View {
        HStack(alignment: .top, spacing: Spacing.lg) {
            Image(systemName: Icon.pin)
                .font(.system(size: ComponentSize.iconSmall))
                .foregroundStyle(AppColor.onSurfaceVariant)
                .frame(width: ComponentSize.icon)
                .padding(.top, 2)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 6) {
                Text(address).typeStyle(.bodyMedium).foregroundStyle(AppColor.onSurface)
                SmallButton(tr("plc_open_maps"), icon: Icon.map) { onOpenMap() }
            }
            Spacer(minLength: 0)
        }
        .padding(.vertical, Spacing.md)
    }
}

/// Wishlist-only: the "Muốn đi" toggle with voters ("Đưa vào lịch trình" is the sticky footer).
private struct WishlistActions: View {
    let state: PlaceDetailUiState
    let place: Place
    let snapshot: ItinerarySnapshot
    let onIntent: (PlaceDetailIntent) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.sm) {
            HStack(spacing: Spacing.sm) {
                SmallButton(tr("wsh_vote_button", ["n": String(place.voterIds.count)]), icon: state.votedByMe ? Icon.heartFilled : Icon.heart,
                            kind: state.votedByMe ? .primary : .ghost) { onIntent(.toggleVote) }
                    .disabled(!state.canVote)
                    .accessibilityAddTraits(state.votedByMe ? .isSelected : [])
                if !place.voterIds.isEmpty {
                    AvatarStack(place.voterIds.map { (name: snapshot.name(of: $0), seed: $0.rawValue) }, ring: AppColor.contentTray)
                }
            }
        }
    }
}

#Preview("Loading") { NavigationStack { PlaceDetailScreen(state: PreviewData.placeDetailLoading, onIntent: { _ in }) } }
#Preview("In day · owner") { NavigationStack { PlaceDetailScreen(state: PreviewData.placeDetailOwner, onIntent: { _ in }) } }
#Preview("Wishlist · participant") {
    NavigationStack { PlaceDetailScreen(state: PreviewData.placeDetailWishlistParticipant, onIntent: { _ in }) }
}
#Preview("Wishlist · owner") { NavigationStack { PlaceDetailScreen(state: PreviewData.placeDetailWishlistOwner, onIntent: { _ in }) } }
#Preview("Wishlist · day sheet") { NavigationStack { PlaceDetailScreen(state: PreviewData.placeDetailDaySheet, onIntent: { _ in }) } }
#Preview("Wishlist · no dates") { NavigationStack { PlaceDetailScreen(state: PreviewData.placeDetailNoDates, onIntent: { _ in }) } }
#Preview("Settling · notes only") { NavigationStack { PlaceDetailScreen(state: PreviewData.placeDetailSettling, onIntent: { _ in }) } }
#Preview("Deleted") { NavigationStack { PlaceDetailScreen(state: PreviewData.placeDetailDeleted, onIntent: { _ in }) } }
