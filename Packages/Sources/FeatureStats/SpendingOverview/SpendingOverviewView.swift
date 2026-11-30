import CoreModel
import CoreModelUI
import DesignSystem
import ExpenseDomain
import SwiftUI

/// SCR-026 entry (root tab "Thống kê").
struct SpendingOverviewView: View {
    @StateObject private var viewModel: SpendingOverviewViewModel
    @Environment(\.calendar) private var calendar
    let navigation: StatsNavigation
    @State private var snackbar: SnackbarMessage?

    init(viewModel: @autoclosure @escaping () -> SpendingOverviewViewModel, navigation: StatsNavigation) {
        _viewModel = StateObject(wrappedValue: viewModel())
        self.navigation = navigation
    }

    var body: some View {
        SpendingOverviewScreen(state: viewModel.state, onIntent: viewModel.send)
            .snackbar($snackbar)
            .task {
                viewModel.send(.localeChanged(firstWeekday: calendar.firstWeekday))
                await viewModel.observe()
            }
            .onChange(of: calendar.firstWeekday) { viewModel.send(.localeChanged(firstWeekday: $0)) }
            .task {
                for await effect in viewModel.effects.stream() {
                    switch effect {
                    case .snackbar(let text):
                        snackbar = SnackbarMessage(text, style: .error, actionTitle: tr("action_retry")) { viewModel.send(.retry) }
                    case .openTrip(let id): navigation.openTripStats(id)
                    }
                }
            }
    }
}

/// Stateless SCR-026: large top app bar with the period controls in the header band, content in the tray.
struct SpendingOverviewScreen: View {
    let state: SpendingOverviewUiState
    let onIntent: (SpendingOverviewIntent) -> Void

    var body: some View {
        VStack(spacing: 0) {
            BrandHeader(tr("spo_title")) {
                EmptyView()
            } bottom: {
                PeriodHeader(
                    period: state.period, label: state.rangeLabel, canGoNext: state.canGoNext,
                    onPeriod: { onIntent(.selectPeriod($0)) }, onPrevious: { onIntent(.previous) },
                    onNext: { onIntent(.next) }, onCurrent: { onIntent(.backToCurrent) }
                )
            }
            content
        }
        .rootHeaderBackground()
        .hidesNavigationBar()
    }

    @ViewBuilder private var content: some View {
        if state.isLoading {
            LoadingState().frame(maxHeight: .infinity, alignment: .top).contentTray()
        } else if let error = state.loadError {
            ScrollView {
                if error == .offline {
                    EmptyState(
                        illustration: Illustration(.offline),
                        title: tr("spo_err_no_cache_title", ["period": state.periodPhrase]),
                        message: tr("spo_need_network")
                    ) { GhostButton(tr("action_retry"), icon: Icon.retry) { onIntent(.retry) } }
                } else {
                    ErrorState(
                        title: tr("spo_err_load_title", ["period": state.periodPhrase]),
                        message: ErrorText.loadBody(AppError(error))
                    ) { onIntent(.retry) }
                }
            }
            .contentTray()
        } else if let overview = state.overview {
            ScreenBody { sections(overview) }
        }
    }

    @ViewBuilder private func sections(_ overview: SpendingOverview) -> some View {
        if state.isStale {
            OfflineNote(tr("spo_updated_at", ["time": DateText.time(overview.fetchedAt, timeZone: .current)]))
        }
        // The period keeps every card when it has no data: zeros and empty cards (no layout jump between periods).
        PaidSummaryCard(
            totals: state.totals, currencies: state.currencies, bars: state.bars,
            onCurrency: { onIntent(.selectCurrency($0)) }
        )
        TravelTicket(travel: overview.travel)
        categories
        SectionHeader(tr("spo_by_trip")) { Text(tr("spo_trip_count", ["n": String(overview.trips.count)])) }
        if overview.trips.isEmpty {
            EmptyCard(tr("spo_empty", ["period": state.periodPhrase]), hue: .blue, mini: .statsEmptyTripsMini)
        } else {
            VStack(spacing: 10) {   // wireframe `.tscs`: one card per trip, 10pt apart
                ForEach(overview.trips) { trip in
                    TripSpendingCard(trip: trip, showsDaysInPeriod: state.period == .week) { onIntent(.openTrip(trip.tripId)) }
                }
            }
        }
    }

    @ViewBuilder private var categories: some View {
        SectionHeader(tr("spo_by_category")) { Text(tr("spo_my_share")) }
        if let categories = state.categories, !categories.shares.isEmpty {
            Card {
                VStack(spacing: Spacing.md) {
                    ForEach(categories.shares) { share in
                        CategoryShareRow(share: share, percent: categories.percent(of: share), total: categories.total)
                    }
                }
            }
        } else {
            EmptyCard(tr("spo_empty_categories", ["period": state.periodPhrase]), hue: .coral, mini: .statsEmptyExpensesMini)
        }
    }
}

#Preview("Content") { SpendingOverviewScreen(state: StatsPreviewData.content, onIntent: { _ in }) }
#Preview("Offline cache") { SpendingOverviewScreen(state: StatsPreviewData.stale, onIntent: { _ in }) }
#Preview("Empty") { SpendingOverviewScreen(state: StatsPreviewData.empty, onIntent: { _ in }) }
#Preview("Offline, no cache") { SpendingOverviewScreen(state: StatsPreviewData.offlineNoCache, onIntent: { _ in }) }
#Preview("Loading") { SpendingOverviewScreen(state: SpendingOverviewUiState(), onIntent: { _ in }) }

#Preview("Week") { SpendingOverviewScreen(state: previewVariant(StatsPreviewData.content) { $0.period = .week }, onIntent: { _ in }) }
#Preview("Year") { SpendingOverviewScreen(state: previewVariant(StatsPreviewData.content) { $0.period = .year }, onIntent: { _ in }) }
