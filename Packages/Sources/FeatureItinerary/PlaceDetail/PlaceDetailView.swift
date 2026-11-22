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
                    case .close: navigation.close()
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
            case .loading: LoadingState()
            case .missing:
                ErrorState(title: tr("plc_err_deleted_title"), message: tr("plc_err_deleted_body"),
                           retryTitle: tr("action_back")) { onIntent(.back) }
            case .content:
                if let place = state.place, let snapshot = state.snapshot { content(place, snapshot) }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(AppColor.background)
        .topBar(state.place?.name ?? "")
        .toolbar { ToolbarItemGroup(placement: .navigationBarTrailing) { toolbarItems } }
        .confirmationDialog(tr("plc_delete_confirm"), isPresented: Binding(
            get: { state.isConfirmingDelete }, set: { if !$0 { onIntent(.cancelDelete) } }
        ), titleVisibility: .visible) {
            Button(tr("plc_delete"), role: .destructive) { onIntent(.confirmDelete) }
            Button(tr("action_cancel"), role: .cancel) { onIntent(.cancelDelete) }
        }
        .sheet(isPresented: Binding(get: { state.dayPicker != nil }, set: { if !$0 { onIntent(.dismissDayPicker) } })) {
            DayPickerSheet(
                title: tr(state.dayPicker == .schedule ? "plc_choose_day" : "plc_move_to_day"),
                options: (state.snapshot?.overview.days ?? []).map { .init(day: $0.day, placeCount: $0.timeline.placeCount) },
                initial: state.place?.dayId,
                confirmTitle: { tr("wsh_pick_day_confirm", ["k": String($0.index)]) },
                onConfirm: { onIntent(.pickDay($0)) }, onClose: { onIntent(.dismissDayPicker) }
            )
        }
    }

    @ViewBuilder private var toolbarItems: some View {
        if state.canEdit {
            TopBarIconButton(Icon.edit, accessibilityLabel: tr("plc_edit")) { onIntent(.edit) }
        }
        if state.canMoveDay || state.canDelete {
            Menu {
                if state.canMoveDay {
                    Button { onIntent(.requestMoveDay) } label: { Label(tr("plc_move_to_day"), systemImage: Icon.calendar) }
                }
                if state.canDelete {
                    Button(role: .destructive) { onIntent(.requestDelete) } label: { Label(tr("plc_delete"), systemImage: Icon.delete) }
                }
            } label: {
                Image(systemName: Icon.more).frame(minWidth: TouchTarget.minimum, minHeight: TouchTarget.minimum)
            }
            .accessibilityLabel(tr("action_more"))
        }
    }

    private func content(_ place: Place, _ snapshot: ItinerarySnapshot) -> some View {
        ScreenBody {
            HStack(spacing: Spacing.sm) {
                CategoryThumb(place.category)
                Tag(place.category.label)
                Button { onIntent(.openSyncStatus) } label: { SyncBadge(place.syncStatus) }.buttonStyle(.plain)
            }
            if place.isWishlist { WishlistActions(state: state, place: place, snapshot: snapshot, onIntent: onIntent) }
            GroupedSection {
                ListRow(title: timeText(place, snapshot), leadingIcon: Icon.clock)
                if let address = place.address {
                    RowDivider()
                    HStack {
                        ListRow(title: address, leadingIcon: Icon.pin)
                        SmallButton(tr("plc_open_maps"), icon: Icon.map) { onIntent(.openMap) }
                    }
                }
            }
            if !place.estimatedCosts.isEmpty {
                PlaceCostsCard(place: place, totalBase: snapshot.totalBase(of: place), baseCurrency: snapshot.trip.baseCurrency,
                               memberCount: snapshot.overview.activeMemberCount)
            }
            if place.note != nil || place.url != nil {
                Card {
                    if let note = place.note { Text(note).typeStyle(.body) }
                    if let url = place.url {
                        Button { onIntent(.openLink) } label: {
                            Label(url.host ?? url.absoluteString, systemImage: Icon.link).typeStyle(.label).foregroundStyle(AppColor.primary)
                        }
                        .buttonStyle(.plain)
                        .accessibilityHint(tr("psr_field_url"))
                    }
                }
            }
            if !place.isWishlist && place.fromWishlist {
                Text(tr("plc_from_wishlist", ["name": snapshot.name(of: place.createdBy), "n": String(place.voterIds.count)]))
                    .typeStyle(.caption).foregroundStyle(AppColor.onSurfaceMuted)
            }
            HStack(spacing: Spacing.sm) {
                MemberAvatar(name: snapshot.name(of: place.createdBy), seed: place.createdBy.rawValue, size: .small)
                Text(tr("plc_added_by", [
                    "name": snapshot.name(of: place.createdBy),
                    "time": DateText.dayMonthTime(place.createdAt, timeZone: snapshot.trip.timeZone),
                ]))
                .typeStyle(.caption).foregroundStyle(AppColor.onSurfaceMuted)
            }
        }
    }

    private func timeText(_ place: Place, _ snapshot: ItinerarySnapshot) -> String {
        guard let day = snapshot.day(place.dayId) else {
            let wishlist = tr("plc_wishlist")
            guard let duration = place.durationMinutes else { return wishlist }
            return ItineraryText.dot(wishlist, ItineraryText.dot(tr("plc_duration_suggested"), ItineraryText.duration(duration)))
        }
        guard let start = place.startMinute else { return tr("plc_time_row_untimed", ["n": String(day.index)]) }
        let duration = place.durationMinutes ?? 0
        return tr("plc_time_row", [
            "n": String(day.index), "start": DateText.clock(minutes: start), "end": DateText.clock(minutes: min(start + duration, 1440)),
            "duration": place.durationMinutes.map(ItineraryText.duration) ?? tr("iti_no_duration"),
        ])
    }
}

/// Wishlist-only actions: "Đưa vào lịch trình" (Owner) and the "Muốn đi" toggle with voters.
private struct WishlistActions: View {
    let state: PlaceDetailUiState
    let place: Place
    let snapshot: ItinerarySnapshot
    let onIntent: (PlaceDetailIntent) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.sm) {
            if state.canSchedule {
                PrimaryButton(tr("plc_move_to_itinerary"), icon: Icon.calendarAdd) { onIntent(.requestSchedule) }
            }
            HStack(spacing: Spacing.sm) {
                SmallButton(tr("plc_vote"), icon: state.votedByMe ? Icon.heartFilled : Icon.heart,
                            kind: state.votedByMe ? .primary : .ghost) { onIntent(.toggleVote) }
                    .disabled(!state.canVote)
                    .accessibilityValue(tr("plc_vote_count", ["n": String(place.voterIds.count)]))
                    .accessibilityAddTraits(state.votedByMe ? .isSelected : [])
                AvatarStack(place.voterIds.prefix(3).map { (name: snapshot.name(of: $0), seed: $0.rawValue) })
                Text(tr("plc_vote_count", ["n": String(place.voterIds.count)])).typeStyle(.caption).foregroundStyle(AppColor.onSurfaceMuted)
            }
        }
    }
}

#Preview("Loading") { NavigationStack { PlaceDetailScreen(state: PreviewData.placeDetailLoading, onIntent: { _ in }) } }
#Preview("In day · owner") { NavigationStack { PlaceDetailScreen(state: PreviewData.placeDetailOwner, onIntent: { _ in }) } }
#Preview("Wishlist · participant") {
    NavigationStack { PlaceDetailScreen(state: PreviewData.placeDetailWishlistParticipant, onIntent: { _ in }) }
}
#Preview("Settling · notes only") { NavigationStack { PlaceDetailScreen(state: PreviewData.placeDetailSettling, onIntent: { _ in }) } }
#Preview("Deleted") { NavigationStack { PlaceDetailScreen(state: PreviewData.placeDetailDeleted, onIntent: { _ in }) } }
