import CoreModel
import CoreModelUI
import DesignSystem
import HistoryDomain
import SwiftUI

/// SCR-020 entry.
struct HistoryView: View {
    @StateObject private var viewModel: HistoryViewModel
    let navigation: HistoryNavigation
    @State private var snackbar: SnackbarMessage?

    init(viewModel: @autoclosure @escaping () -> HistoryViewModel, navigation: HistoryNavigation) {
        _viewModel = StateObject(wrappedValue: viewModel())
        self.navigation = navigation
    }

    var body: some View {
        HistoryScreen(state: viewModel.state, onIntent: viewModel.send)
            .snackbar($snackbar)
            .task { await viewModel.observe() }
            .task {
                for await effect in viewModel.effects.stream() {
                    switch effect {
                    case .snackbar(let text, let retry):
                        snackbar = SnackbarMessage(
                            text, style: .error, actionTitle: retry == nil ? nil : tr("action_retry"),
                            action: retry.map { intent in { @MainActor in viewModel.send(intent) } }
                        )
                    case .open(let entry): open(entry)
                    }
                }
            }
    }

    private func open(_ entry: HistoryEntry) {
        switch entry.category {
        case .expense: if let id = entry.targetId { navigation.openExpense(entry.tripId, id) }
        case .settlement: navigation.openSettlements(entry.tripId)
        case .member: navigation.openMembers(entry.tripId)
        case .itinerary, .wishlist: if let id = entry.targetId { navigation.openPlace(entry.tripId, id) }
        case .trip: break // SRS SCR-020 open question: no target for trip rows.
        case .prep: break // prep rows have no screen of their own (SCR-036 is a tab)
        }
    }
}

/// Stateless SCR-020.
struct HistoryScreen: View {
    let state: HistoryUiState
    let onIntent: (HistoryIntent) -> Void

    var body: some View {
        content
            .topBar(tr("his_title"))
            .sheet(isPresented: Binding(get: { state.showsActorPicker }, set: { if !$0 { onIntent(.dismissActorPicker) } })) {
                ActorPickerSheet(members: state.members, selected: state.filter.actorMemberId) { onIntent(.selectActor($0)) }
            }
    }

    @ViewBuilder private var content: some View {
        if state.isLoading {
            LoadingState().frame(maxHeight: .infinity, alignment: .top).contentTray()
        } else if let error = state.loadError, state.entries.isEmpty {
            ErrorState(
                title: tr("his_err_load_title"), message: ErrorText.loadBody(AppError(error)), retryTitle: tr("his_retry")
            ) { onIntent(.retry) }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .contentTray()
        } else {
            ScreenBody {
                HistoryFilterBar(
                    filter: state.filter, actorName: state.actorName,
                    onCategory: { onIntent(.selectCategory($0)) }, onActor: { onIntent(.openActorPicker) }
                )
                if state.isStale { Banner(tr("his_offline_banner"), style: .warning) }
                if state.entries.isEmpty {
                    EmptyState(illustration: Illustration(.emptyArchive), title: tr("his_empty"))
                }
                ForEach(state.sections) { section in
                    SectionHeader(dayTitle(section.date))
                    GroupedSection {
                        ForEach(section.rows) { row in
                            HistoryRowView(
                                row: row, timeZone: state.timeZone, isExpanded: state.expanded.contains(row.id),
                                onOpen: { onIntent(.open($0)) }, onToggle: { onIntent(.toggleGroup(row.id)) }
                            )
                            if row.id != section.rows.last?.id { RowDivider() }
                        }
                    }
                }
                loadMoreFooter
            }
        }
    }

    @ViewBuilder private var loadMoreFooter: some View {
        if state.loadMoreFailed {
            BlockError(title: tr("his_err_load_more"), message: tr("err_block_server_body")) { onIntent(.loadMore) }
        } else if state.nextCursor != nil && !state.isStale {
            if state.isLoadingMore {
                ProgressView().frame(maxWidth: .infinity)
            } else {
                SmallButton(tr("his_load_more")) { onIntent(.loadMore) }.frame(maxWidth: .infinity)
            }
        }
    }

    /// "Hôm nay · 13/12", "Hôm qua · 12/12", else "13/12/2026" (trip timezone).
    private func dayTitle(_ date: LocalDate) -> String {
        let today = LocalDate(Date(), in: state.timeZone)
        if date == today { return tr("his_day_today", ["date": DateText.dayMonth(date)]) }
        if date == today.adding(days: -1) { return tr("his_day_yesterday", ["date": DateText.dayMonth(date)]) }
        return DateText.full(date)
    }
}

#Preview("Content") { NavigationStack { HistoryScreen(state: HistoryPreviewData.content, onIntent: { _ in }) } }
#Preview("Offline cache") { NavigationStack { HistoryScreen(state: HistoryPreviewData.stale, onIntent: { _ in }) } }
#Preview("Empty") { NavigationStack { HistoryScreen(state: HistoryPreviewData.empty, onIntent: { _ in }) } }
#Preview("Error") { NavigationStack { HistoryScreen(state: HistoryPreviewData.error, onIntent: { _ in }) } }
#Preview("Loading") { NavigationStack { HistoryScreen(state: HistoryUiState(), onIntent: { _ in }) } }
