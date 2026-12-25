import CoreModel
import CoreModelUI
import DesignSystem
import ItineraryDomain
import SwiftUI

/// SCR-005 entry: tab body under the SCR-028 band (no header of its own).
struct ItineraryView: View {
    @StateObject private var viewModel: ItineraryViewModel
    let navigation: ItineraryNavigation
    @State private var snackbar: SnackbarMessage?

    init(viewModel: @autoclosure @escaping () -> ItineraryViewModel, navigation: ItineraryNavigation) {
        _viewModel = StateObject(wrappedValue: viewModel())
        self.navigation = navigation
    }

    var body: some View {
        ItineraryScreen(state: viewModel.state, onIntent: viewModel.send)
            .snackbar($snackbar)
            .task { await viewModel.observe() }
            .task {
                for await effect in viewModel.effects.stream() {
                    switch effect {
                    case .navigate(let route): navigation.open(route)
                    case .openDayBudget(let trip, let day): navigation.openDayBudget(trip, day)
                    case .openTripEdit(let trip): navigation.openTripEdit(trip, nil)
                    case .snackbar(let text): snackbar = SnackbarMessage(text, style: .error)
                    }
                }
            }
    }
}

/// Round tonal 48 button beside the view switch (or alone when the trip has no dates).
private struct MapEntryButton: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: Icon.map)
                .font(.system(size: ComponentSize.iconSmall))
                .foregroundStyle(AppColor.primary)
                .frame(width: ComponentSize.iconButton, height: ComponentSize.iconButton)
                .background(AppColor.segmentTrack, in: Circle())
                .frame(minWidth: TouchTarget.minimum, minHeight: TouchTarget.minimum)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(tr("iti_open_map"))
    }
}

struct ItineraryScreen: View {
    let state: ItineraryUiState
    let onIntent: (ItineraryIntent) -> Void

    var body: some View {
        Group {
            switch state.phase {
            case .loading: LoadingState()
            case .missing:
                ErrorState(title: tr("trd_err_load_title"), message: tr("trd_err_load_server"), onRetry: nil)
            case .content:
                if let overview = state.overview { content(overview) }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .overlay(alignment: .bottomTrailing) {
            if state.phase == .content && state.canAdd {
                ExtendedFab(tr("iti_fab_add")) { onIntent(.addItem) }.padding(Spacing.lg)
            }
        }
        .confirmationDialog(
            DateText.clock(minutes: state.slotPromptMinute ?? 0),
            isPresented: Binding(get: { state.slotPromptMinute != nil }, set: { if !$0 { onIntent(.dismissSlot) } }),
            titleVisibility: .visible
        ) {
            Button(tr("iti_slot_add_new")) { onIntent(.slotAddNew) }
            Button(tr("iti_slot_from_wishlist")) { onIntent(.slotFromWishlist) }
            Button(tr("action_cancel"), role: .cancel) { onIntent(.dismissSlot) }
        }
        .sheet(item: Binding(get: { state.overflow }, set: { if $0 == nil { onIntent(.dismissOverflow) } })) { selection in
            let overflow = selection.overflow
            PlaceListSheet(
                title: tr("iti_overlap_title", ["start": DateText.clock(minutes: overflow.start), "end": DateText.clock(minutes: overflow.end)]),
                subtitle: tr("iti_overlap_subtitle", ["n": String(overflow.places.count), "k": String(selection.dayIndex)]),
                timed: overflow.places, currency: state.overview?.trip.baseCurrency ?? .vnd,
                canEdit: state.permissions?.canEditItinerary == true,
                placeTotal: { state.snapshot?.totalBase(of: $0) }, onClose: { onIntent(.dismissOverflow) }, onIntent: onIntent
            )
        }
        .sheet(
            item: Binding(get: { state.daySheetPlan }, set: { if $0 == nil { onIntent(.dismissDaySheet) } }),
            onDismiss: { onIntent(.daySheetDismissed) }
        ) { plan in
            let currency = state.overview?.trip.baseCurrency ?? .vnd
            PlaceListSheet(
                title: TripOverviewList.title(plan.day),
                subtitle: tr("iti_trip_row_summary", [
                    "n": String(plan.timeline.placeCount), "budget": ItineraryText.money(plan.budgetBase, currency),
                ]),
                timed: plan.timeline.timed, untimed: plan.timeline.untimed, currency: currency,
                canEdit: state.permissions?.canEditItinerary == true,
                placeTotal: { state.snapshot?.totalBase(of: $0) }, onClose: { onIntent(.dismissDaySheet) },
                onOpenTimeline: { onIntent(.selectDay(plan.id)) },
                onAddToDay: state.permissions?.canEditItinerary == true ? { onIntent(.addToDay(plan.id)) } : nil,
                onIntent: onIntent
            )
        }
        .sheet(item: Binding(get: { state.picker }, set: { if $0 == nil { onIntent(.dismissPicker) } })) { picker in
            pickerSheet(picker)
        }
    }

    private func content(_ overview: ItineraryOverview) -> some View {
        // An empty day fills the viewport so "Chưa có hoạt động nào" centres under the day strip, clear of the FAB.
        let emptyDay = state.hasDates && state.viewMode == .day && state.selectedDay?.timeline.placeCount == 0
        return ScreenBody(clearsFab: true, fillsViewport: emptyDay) {
            // No dates: no Theo ngày / Toàn chuyến switch, day strip or time axis (wireframe 04 "chưa có ngày").
            if state.hasDates {
                HStack(spacing: Spacing.sm) {
                    SegmentedControl(
                        options: [tr("iti_view_day"), tr("iti_view_trip")],
                        selection: Binding(get: { state.viewMode.rawValue },
                                           set: { onIntent(.selectMode(ItineraryViewMode(rawValue: $0) ?? .day)) })
                    )
                    // SCR-038 needs the iOS 17 MapKit views.
                    if #available(iOS 17, *) { MapEntryButton { onIntent(.openMap) } }
                }
            } else if #available(iOS 17, *) {
                // No dates: the map still shows the Wishlist pins ("Tất cả").
                HStack { Spacer(); MapEntryButton { onIntent(.openMap) } }
            }
            if state.viewMode == .trip || !state.hasDates {
                BudgetLine(budget: overview.budget)
                WishlistEntryCard(count: state.wishlistCount, tripTotal: nil) { onIntent(.openWishlist) }
            } else {
                // Day view: the trip total rides on the Muốn đi card (wireframe 04 "Theo ngày").
                WishlistEntryCard(
                    count: state.wishlistCount,
                    tripTotal: MoneyFormat.string(Money(overview.budget.totalBase, overview.budget.baseCurrency))
                ) { onIntent(.openWishlist) }
                MissingFxNote(budget: overview.budget)
            }
            if !state.hasDates {
                let isOwner = overview.permissions.canEditItinerary
                NoDatesCard(isOwner: isOwner) { onIntent(.setDate) }
                // Still "Chưa có hoạt động nào": without days nothing is on the itinerary yet.
                EmptyDay(isOwner: isOwner, illustrationScale: isOwner ? 80.0 / 136 : 104.0 / 136)
            } else if state.viewMode == .trip {
                TripOverviewList(
                    days: overview.days, currency: overview.trip.baseCurrency, canAddDay: state.canAddDay,
                    isOnline: state.isOnline, onIntent: onIntent
                )
            } else {
                dayContent(overview)
            }
            if state.canAddDay && !state.isOnline { OfflineNote(tr("iti_error_offline")) }
        }
    }

    @ViewBuilder
    private func dayContent(_ overview: ItineraryOverview) -> some View {
        let canEdit = overview.permissions.canEditItinerary
        DayStrip(
            days: overview.days, selected: state.selectedDay?.id, canAddDay: state.canAddDay, isOnline: state.isOnline,
            isAddingDay: state.isAddingDay, onIntent: onIntent
        )
        if let plan = state.selectedDay {
            DayHeader(plan: plan, currency: overview.trip.baseCurrency, canEdit: canEdit, onIntent: onIntent)
            if plan.timeline.placeCount == 0 {
                EmptyDay(isOwner: canEdit, illustrationScale: canEdit ? 104.0 / 136 : 1)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                if !plan.timeline.untimed.isEmpty {
                    UntimedTray(places: plan.timeline.untimed, canEdit: canEdit, onIntent: onIntent)
                }
                DayTimelineView(
                    plan: plan, showsNow: plan.isToday && overview.trip.status == .ongoing,
                    timeZone: overview.trip.timeZone, canEdit: canEdit, currency: overview.trip.baseCurrency,
                    placeTotal: { state.snapshot?.totalBase(of: $0) }, onIntent: onIntent
                )
            }
        }
    }

    @ViewBuilder
    private func pickerSheet(_ picker: PlacePicker) -> some View {
        switch picker.kind {
        case .time:
            // Same 5-minute wheel as SCR-007; opens after the day's last timed place when the item has no start.
            let places = state.snapshot?.places ?? []
            let place = places.first { $0.id == picker.placeId }
            StartTimeSheet(
                initialMinute: picker.currentMinute ?? TimelineLayout.suggestedStartMinute(places, dayId: place?.dayId),
                duration: place?.durationMinutes ?? TimelineLayout.missingDurationMinutes, canClear: picker.currentMinute != nil,
                onDone: { onIntent(.pickTime($0)) }, onClear: { onIntent(.pickTime(nil)) }, onClose: { onIntent(.dismissPicker) }
            )
        case .day:
            DayPickerSheet(
                title: tr("iti_move_to_day"),
                options: (state.overview?.days ?? []).map { DayPickerSheet.Option(day: $0.day, placeCount: $0.timeline.placeCount) },
                initial: state.snapshot?.places.first { $0.id == picker.placeId }?.dayId ?? state.selectedDay?.id,
                confirmTitle: { tr("wsh_pick_day_confirm", ["k": String($0.index)]) },
                onConfirm: { onIntent(.pickDay($0)) }, onClose: { onIntent(.dismissPicker) }
            )
        }
    }
}

/// "Ngân sách dự kiến 4.200.000đ" (+ missing fx note).
private struct BudgetLine: View {
    let budget: PlannedBudget
    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: Spacing.xs) {
                Text(tr("iti_budget_label")).typeStyle(.bodySmall).foregroundStyle(AppColor.onSurfaceVariant)
                MoneyText(Money(budget.totalBase, budget.baseCurrency), style: .bodySmall)  // whole line `.m`
            }
            MissingFxNote(budget: budget)
        }
        .accessibilityElement(children: .combine)
    }
}

private struct MissingFxNote: View {
    let budget: PlannedBudget
    var body: some View {
        if !budget.missingFxCurrencies.isEmpty {
            Text(tr("iti_budget_missing_fx", ["currencies": budget.missingFxCurrencies.map(\.rawValue).joined(separator: ", ")]))
                .typeStyle(.bodySmall).foregroundStyle(AppColor.onWarningContainer)
        }
    }
}

/// Dashed suggestion card "Muốn đi · n mục" (+ "Cả chuyến …" in day view) → SCR-029.
private struct WishlistEntryCard: View {
    let count: Int
    let tripTotal: String?
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            Card(style: .soft) {
                HStack(spacing: Spacing.sm) {
                    // wireframe: "Muốn đi · n mục" without an icon, 16pt padding.
                    Text(tr("iti_wishlist_card", ["n": String(count)])).typeStyle(.bodyMedium).foregroundStyle(AppColor.onSurface)
                        .lineLimit(1)
                    Spacer(minLength: Spacing.sm)
                    if let tripTotal {
                        Text(tr("iti_trip_total", ["amount": tripTotal])).typeStyle(.bodySmall).foregroundStyle(AppColor.onSurfaceVariant)
                            .lineLimit(1)
                    } else {
                        Image(systemName: Icon.chevronRight).font(.system(size: ComponentSize.iconChip)).foregroundStyle(AppColor.onSurfaceVariant)
                    }
                }
                .frame(minHeight: 24)
            }
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
    }
}

/// "Chưa có ngày đi" (wireframe `.card.nodate`): one row in a white card, art | title + line | owner's tonal
/// "Đặt ngày" (→ SCR-004 edit). Member: calendar + × art, no button.
private struct NoDatesCard: View {
    let isOwner: Bool
    let onSetDate: () -> Void
    var body: some View {
        Card(padding: Spacing.md) {
            HStack(spacing: 10) {
                Illustration(isOwner ? .noDatesOwner : .noDatesMember, scale: isOwner ? 40.0 / 44 : 1)
                VStack(alignment: .leading, spacing: 2) {
                    Text(tr(isOwner ? "iti_no_date_title" : "iti_no_date_participant"))
                        .typeFace(.titleCard, size: 15, lineHeight: 20).foregroundStyle(AppColor.onSurface)
                    Text(tr(isOwner ? "iti_no_date_body" : "iti_no_date_participant_body"))
                        .typeStyle(.bodySmall).foregroundStyle(AppColor.onSurfaceVariant)
                }
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                if isOwner { SmallButton(tr("iti_set_date"), action: onSetDate) }
            }
        }
    }
}

/// "Chưa có hoạt động nào", no button: the owner adds with the FAB "+ Thêm" (one add entry per screen).
/// `illustrationScale`: smaller art on screens with the FAB / the no-dates card (wireframe 104×89, 80×68).
private struct EmptyDay: View {
    let isOwner: Bool
    let illustrationScale: CGFloat
    var body: some View {
        EmptyState(
            illustration: Illustration(.emptyItinerary, scale: illustrationScale),
            title: tr(isOwner ? "iti_empty_title" : "iti_empty_participant"),
            message: tr(isOwner ? "iti_empty_body" : "iti_empty_participant_body")
        )
    }
}

#Preview("Loading") { ItineraryScreen(state: PreviewData.itineraryLoading, onIntent: { _ in }) }
#Preview("Day · owner") { ItineraryScreen(state: PreviewData.itineraryOwner, onIntent: { _ in }) }
#Preview("Day · overlap") { ItineraryScreen(state: PreviewData.itineraryOverlap, onIntent: { _ in }) }
#Preview("Whole trip") { ItineraryScreen(state: PreviewData.itineraryWholeTrip, onIntent: { _ in }) }
#Preview("Empty · owner") { ItineraryScreen(state: PreviewData.itineraryEmptyOwner, onIntent: { _ in }) }
#Preview("Empty · participant") { ItineraryScreen(state: PreviewData.itineraryEmptyParticipant, onIntent: { _ in }) }
#Preview("No dates · owner") { ItineraryScreen(state: PreviewData.itineraryNoDatesOwner, onIntent: { _ in }) }
#Preview("No dates · participant") { ItineraryScreen(state: PreviewData.itineraryNoDatesParticipant, onIntent: { _ in }) }
#Preview("Locked") { ItineraryScreen(state: PreviewData.itineraryLocked, onIntent: { _ in }) }

#Preview("Overflow sheet") {
    ItineraryScreen(state: previewVariant(PreviewData.itineraryOverlap) { state in
        state.overflow = state.selectedDay?.timeline.overflows.first.map { OverflowSelection(overflow: $0, dayIndex: 1) }
    }, onIntent: { _ in })
}

#Preview("Day sheet") {
    ItineraryScreen(state: previewVariant(PreviewData.itineraryWholeTrip) { state in
        state.daySheet = state.overview?.days.first?.id
    }, onIntent: { _ in })
}
