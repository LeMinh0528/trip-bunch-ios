import CoreModel
import CoreModelUI
import DesignSystem
import ItineraryDomain
import SwiftUI

/// SCR-029 entry.
struct WishlistView: View {
    @StateObject private var viewModel: WishlistViewModel
    let navigation: ItineraryNavigation
    @State private var snackbar: SnackbarMessage?

    init(viewModel: @autoclosure @escaping () -> WishlistViewModel, navigation: ItineraryNavigation) {
        _viewModel = StateObject(wrappedValue: viewModel())
        self.navigation = navigation
    }

    var body: some View {
        WishlistScreen(state: viewModel.state, onIntent: viewModel.send)
            .snackbar($snackbar)
            .task { await viewModel.observe() }
            .task {
                for await effect in viewModel.effects.stream() {
                    switch effect {
                    case .navigate(let route): navigation.open(route)
                    case .openTripEdit(let trip): navigation.openTripEdit(trip) { viewModel.send(.tripEditClosed) }
                    case .close: navigation.close()
                    case .moved(let text, let trip, let day):
                        snackbar = SnackbarMessage(text, actionTitle: tr("wsh_moved_view")) {
                            navigation.open(.tab(trip, day: day))
                        }
                    case .snackbar(let text): snackbar = SnackbarMessage(text, style: .error)
                    }
                }
            }
    }
}

struct WishlistScreen: View {
    let state: WishlistUiState
    let onIntent: (WishlistIntent) -> Void

    var body: some View {
        content
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .background(AppColor.headerBand.ignoresSafeArea())
            .topBar(title, subtitle: subtitle)
            .navigationBarBackButtonHidden(state.isSelecting)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    if state.isSelecting {
                        TopBarIconButton(Icon.close, accessibilityLabel: tr("wsh_exit_selection"), inToolbar: true) { onIntent(.exitSelection) }
                    }
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    if !state.isSelecting && state.canSelect {
                        SmallButton(tr("wsh_select")) { onIntent(.startSelection) }
                    }
                }
            }
            .overlay(alignment: .bottomTrailing) {
                if state.canAdd && state.phase == .content && !state.isEmpty {
                    ExtendedFab(tr("iti_fab_add")) { onIntent(.add) }.padding(Spacing.lg)
                }
            }
            .safeAreaInset(edge: .bottom) { if state.isSelecting { selectionBar } }
            .sheet(isPresented: Binding(get: { state.isSortSheetOpen }, set: { if !$0 { onIntent(.closeSort) } })) {
                SortSheet(sort: state.sort, onIntent: onIntent)
            }
            .sheet(isPresented: Binding(get: { state.isCategorySheetOpen }, set: { if !$0 { onIntent(.closeCategory) } })) {
                CategoryPickerSheet(selected: state.category, allTitle: tr("flt_category_all"),
                                    onSelect: { onIntent(.setCategory($0)) }, onClose: { onIntent(.closeCategory) })
                    .fullHeightSheet()
            }
            .sheet(isPresented: Binding(get: { state.votersPlaceId != nil }, set: { if !$0 { onIntent(.closeVoters) } })) {
                if let snapshot = state.snapshot { VotersSheet(voters: state.voters, me: state.me?.id, snapshot: snapshot) }
            }
            .sheet(
                isPresented: Binding(get: { state.isDayPickerOpen }, set: { if !$0 { onIntent(.closeDayPicker) } }),
                onDismiss: { onIntent(.dayPickerDismissed) }
            ) {
                DayPickerSheet(
                    title: tr("wsh_pick_day", ["n": String(state.selected.count)]),
                    options: (state.snapshot?.overview.days ?? []).map { .init(day: $0.day, placeCount: $0.timeline.placeCount) },
                    hint: state.dayPickerHint,
                    confirmTitle: { tr("wsh_pick_day_confirm", ["k": String($0.index)]) },
                    onConfirm: { onIntent(.pickDay($0)) }, onClose: { onIntent(.closeDayPicker) },
                    onSetDates: { onIntent(.setDates) }
                )
            }
    }

    private var title: String {
        state.isSelecting ? tr("wsh_selected_count", ["n": String(state.selected.count)]) : tr("iti_wishlist_title")
    }

    private var subtitle: String {
        state.isSelecting ? tr("wsh_selected_sub", ["m": String(state.allPending.count)])
            : tr("wsh_count", ["n": String(state.allPending.count)])
    }

    @ViewBuilder private var content: some View {
        switch state.phase {
        case .loading: LoadingState().frame(maxHeight: .infinity, alignment: .top).contentTray()
        case .missing:
            ErrorState(title: tr("trd_err_load_title"), message: tr("trd_err_load_server"), onRetry: nil)
                .frame(maxWidth: .infinity, maxHeight: .infinity).contentTray()
        case .content:
            if let snapshot = state.snapshot { list(snapshot) }
        }
    }

    private func list(_ snapshot: ItinerarySnapshot) -> some View {
        // Nothing to list: the empty state centres (under the chips when filtering).
        ScreenBody(clearsFab: true, fillsViewport: state.pending.isEmpty && state.scheduled.isEmpty) {
            if state.isEmpty {
                // In-block tonal "+ Thêm" stands in for the FAB; no chips or "Chọn" with nothing to filter.
                EmptyState(illustration: Illustration(.emptyFavorites), title: tr("wsh_empty"), message: tr("wsh_empty_body")) {
                    if state.canAdd { GhostButton(tr("wsh_add")) { onIntent(.add) } }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if !state.isSelecting {
                WishlistFilters(state: state, onIntent: onIntent)
            }
            if state.pending.isEmpty {
                if !state.allPending.isEmpty {
                    // "Của tôi" / category left nothing: say so instead of a lone "Chờ Trưởng nhóm chọn" header.
                    EmptyState(illustration: Illustration(.emptyFavorites), title: tr("wsh_filter_empty"),
                               message: tr("wsh_filter_empty_body"))
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            } else {
                SectionHeader(tr("wsh_section_pending"))
                ForEach(state.pending) { place in
                    WishlistCard(
                        place: place, snapshot: snapshot,
                        mode: state.isSelecting ? .selecting(isSelected: state.selected.contains(place.id))
                            : .normal(canVote: state.permissions?.canVote == true && state.me?.isPlaceholder == false),
                        onTap: { onIntent(state.isSelecting ? .toggleSelect(place.id) : .openPlace(place.id)) },
                        onVote: { onIntent(.toggleVote(place.id)) },
                        onVoters: { onIntent(.openVoters(place.id)) }
                    )
                }
            }
            if !state.scheduled.isEmpty {
                Button { onIntent(.toggleScheduled) } label: {
                    SectionHeader(tr("wsh_section_scheduled_count", ["n": String(state.scheduled.count)])) {
                        Image(systemName: state.isScheduledExpanded ? Icon.chevronUp : Icon.chevronDown)
                            .font(.system(size: ComponentSize.iconChip))
                    }
                }
                .buttonStyle(.plain)
                if state.isScheduledExpanded {
                    ForEach(state.scheduled) { place in
                        WishlistCard(place: place, snapshot: snapshot, mode: .scheduled(snapshot.day(place.dayId)),
                                     onTap: { if !state.isSelecting { onIntent(.openPlace(place.id)) } }, onVote: {}, onVoters: {})
                    }
                }
            }
        }
    }

    private var selectionBar: some View {
        StickyFooter {
            let title = state.targetDay.map { day in
                tr("wsh_move_to_slot", ["time": DateText.clock(minutes: state.target?.startMinute ?? 0), "n": String(day.index)])
            } ?? tr("wsh_move", ["n": String(state.selected.count)])
            PrimaryButton(title, icon: Icon.calendarAdd, isLoading: state.isWriting) { onIntent(.confirmSelection) }
                .disabled(state.selected.isEmpty)
                .environment(\.buttonSize, .regular)  // `.selbar`: regular 40pt button, not the 56pt form footer
        }
        .elevation(.selectionBar)  // `elevation.selectionBar`: 0 -4 16 ink 8 %
    }
}

/// "Phổ biến ▾" · "Của tôi" · "Danh mục ▾" (one row, no horizontal scroll).
private struct WishlistFilters: View {
    let state: WishlistUiState
    let onIntent: (WishlistIntent) -> Void

    var body: some View {
        HStack(spacing: Spacing.sm) {
            Chip(tr(state.sort == .popular ? "wsh_sort_votes" : "wsh_sort_newest"), trailingIcon: Icon.chevronDown) { onIntent(.openSort) }
            Chip(tr("wsh_filter_mine"), isSelected: state.mineOnly) { onIntent(.toggleMine) }
            if let category = state.category {
                Chip(category.label, isSelected: true, trailingIcon: Icon.close) { onIntent(.setCategory(nil)) }
            } else {
                Chip(tr("flt_category"), trailingIcon: Icon.chevronDown) { onIntent(.openCategory) }
            }
        }
    }
}

/// "Ai muốn đi": every voter, view only; drag down or tap the scrim to close.
private struct VotersSheet: View {
    let voters: [MemberID]
    let me: MemberID?
    let snapshot: ItinerarySnapshot

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.md) {
            SheetTitle(tr("wsh_voters_title"))
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(voters, id: \.self) { id in
                        HStack(spacing: Spacing.md) {
                            MemberAvatar(name: snapshot.name(of: id), seed: id.rawValue)
                            Text(id == me ? "\(snapshot.name(of: id)) \(tr("common_you_suffix"))" : snapshot.name(of: id))
                                .typeStyle(.bodyMedium).foregroundStyle(AppColor.onSurface)
                            Spacer(minLength: 0)
                        }
                        .frame(minHeight: TouchTarget.row)
                        .accessibilityElement(children: .combine)
                    }
                }
            }
        }
        .padding(.horizontal, Spacing.lg)
        .shortSheet()
    }
}

private struct SortSheet: View {
    let sort: WishlistSort
    let onIntent: (WishlistIntent) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.md) {
            SheetTitle(tr("wsh_sort_a11y"))
            GroupedSection(isFlat: true) {
                option(.popular, title: tr("wsh_sort_votes"), hint: tr("wsh_sort_votes_hint"))
                RowDivider()
                option(.newest, title: tr("wsh_sort_newest"), hint: nil)
            }
            Spacer(minLength: 0)
        }
        .padding(Spacing.lg)
        .shortSheet()
    }

    private func option(_ value: WishlistSort, title: String, hint: String?) -> some View {
        Button { onIntent(.setSort(value)) } label: {
            HStack(spacing: Spacing.md) {
                RadioIndicator(isOn: sort == value)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).typeStyle(.bodyMedium)
                    if let hint { Text(hint).typeStyle(.bodySmall).foregroundStyle(AppColor.onSurfaceVariant) }
                }
                Spacer()
            }
            .foregroundStyle(AppColor.onSurface)
            .frame(minHeight: TouchTarget.row)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

#Preview("Loading") { NavigationStack { WishlistScreen(state: PreviewData.wishlistLoading, onIntent: { _ in }) } }
#Preview("Owner") { NavigationStack { WishlistScreen(state: PreviewData.wishlistOwner, onIntent: { _ in }) } }
#Preview("Participant") { NavigationStack { WishlistScreen(state: PreviewData.wishlistParticipant, onIntent: { _ in }) } }
#Preview("Selection") { NavigationStack { WishlistScreen(state: PreviewData.wishlistSelecting, onIntent: { _ in }) } }
#Preview("Empty") { NavigationStack { WishlistScreen(state: PreviewData.wishlistEmpty, onIntent: { _ in }) } }

#Preview("Day picker") {
    NavigationStack {
        WishlistScreen(state: previewVariant(PreviewData.wishlistSelecting) { $0.isDayPickerOpen = true }, onIntent: { _ in })
    }
}
