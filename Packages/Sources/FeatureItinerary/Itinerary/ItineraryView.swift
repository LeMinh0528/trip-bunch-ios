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
                    case .openTripEdit(let trip): navigation.openTripEdit(trip)
                    case .snackbar(let text): snackbar = SnackbarMessage(text, style: .error)
                    }
                }
            }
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
        .background(AppColor.background)
        .overlay(alignment: .bottomTrailing) {
            if state.phase == .content && state.canAdd {
                ExtendedFab(tr("action_more")) { onIntent(.addItem) }.padding(Spacing.lg)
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
            OverflowSheet(
                selection: selection, currency: state.overview?.trip.baseCurrency ?? .vnd,
                canEdit: state.permissions?.canEditItinerary == true,
                placeTotal: { state.snapshot?.totalBase(of: $0) }, onIntent: onIntent
            )
        }
        .sheet(item: Binding(get: { state.picker }, set: { if $0 == nil { onIntent(.dismissPicker) } })) { picker in
            pickerSheet(picker)
        }
    }

    private func content(_ overview: ItineraryOverview) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Spacing.sm) {
                SegmentedControl(
                    options: [tr("iti_view_day"), tr("iti_view_trip")],
                    selection: Binding(get: { state.viewMode.rawValue },
                                       set: { onIntent(.selectMode(ItineraryViewMode(rawValue: $0) ?? .day)) })
                )
                BudgetLine(budget: overview.budget)
                WishlistEntryCard(count: state.wishlistCount) { onIntent(.openWishlist) }
                if !state.hasDates {
                    NoDatesCard(isOwner: overview.permissions.canEditItinerary) { onIntent(.setDate) }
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
            .padding(.horizontal, Spacing.lg)
            .padding(.top, Spacing.md)
            .padding(.bottom, 96)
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
                EmptyDay(isOwner: canEdit, onAdd: { onIntent(.addItem) })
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
            TimePickerSheet(
                initialMinute: picker.currentMinute ?? 9 * 60,
                onConfirm: { onIntent(.pickTime($0)) }, onClose: { onIntent(.dismissPicker) }
            )
        case .day:
            DayPickerSheet(
                title: tr("iti_move_to_day"),
                options: (state.overview?.days ?? []).map { DayPickerSheet.Option(day: $0.day, placeCount: $0.timeline.placeCount) },
                initial: state.selectedDay?.id,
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
                Text(tr("iti_budget_label")).typeStyle(.caption).foregroundStyle(AppColor.onSurfaceMuted)
                MoneyText(Money(budget.totalBase, budget.baseCurrency), style: .label)
            }
            if !budget.missingFxCurrencies.isEmpty {
                Text(tr("iti_budget_missing_fx", ["currencies": budget.missingFxCurrencies.map(\.rawValue).joined(separator: ", ")]))
                    .typeStyle(.caption).foregroundStyle(AppColor.onWarningContainer)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

private struct WishlistEntryCard: View {
    let count: Int
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            Card(style: .soft, padding: Spacing.md) {
                ListRow(title: tr("iti_wishlist_card", ["n": String(count)]), leadingIcon: Icon.heart, showsChevron: true)
            }
        }
        .buttonStyle(.plain)
    }
}

private struct NoDatesCard: View {
    let isOwner: Bool
    let onSetDate: () -> Void
    var body: some View {
        PromptCard(icon: Icon.calendar, title: tr("iti_no_date_title"), message: isOwner ? nil : tr("iti_no_date_participant")) {
            if isOwner { PrimaryButton(tr("iti_set_date"), icon: Icon.calendar, action: onSetDate) }
        }
    }
}

private struct EmptyDay: View {
    let isOwner: Bool
    let onAdd: () -> Void
    var body: some View {
        EmptyState(
            illustration: Illustration(Icon.route, satellites: [Icon.pin, Icon.clock]),
            title: tr("iti_empty_title"),
            message: isOwner ? tr("iti_empty_body") : tr("iti_empty_participant")
        ) {
            if isOwner { PrimaryButton(tr("iti_empty_add"), icon: Icon.add, action: onAdd) }
        }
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
