import CoreModel
import CoreModelUI
import DesignSystem
import ExpenseDomain
import SwiftUI

/// SCR-026 entry (root tab "Thống kê").
struct SpendingOverviewView: View {
    @StateObject private var viewModel: SpendingOverviewViewModel
    let navigation: StatsNavigation
    @State private var snackbar: SnackbarMessage?

    init(viewModel: @autoclosure @escaping () -> SpendingOverviewViewModel, navigation: StatsNavigation) {
        _viewModel = StateObject(wrappedValue: viewModel())
        self.navigation = navigation
    }

    var body: some View {
        SpendingOverviewScreen(state: viewModel.state, onIntent: viewModel.send)
            .snackbar($snackbar)
            .task { await viewModel.observe() }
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

/// Stateless SCR-026: header in the band (Clear Band Rule), content below.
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
        .background(AppColor.background)
        .hidesNavigationBar()
    }

    @ViewBuilder private var content: some View {
        if state.isLoading {
            LoadingState()
            Spacer()
        } else if let error = state.loadError {
            ScrollView {
                if error == .offline {
                    EmptyState(
                        illustration: Illustration(Icon.offline),
                        title: tr("spo_err_no_cache_title", ["period": state.rangeLabel.lowercased()]),
                        message: tr("spo_need_network")
                    ) { GhostButton(tr("action_retry"), icon: Icon.retry) { onIntent(.retry) } }
                } else {
                    ErrorState(
                        title: tr("spo_err_load_title", ["period": state.rangeLabel.lowercased()]),
                        message: ErrorText.loadBody(AppError(error))
                    ) { onIntent(.retry) }
                }
            }
        } else if let overview = state.overview {
            ScreenBody { sections(overview) }
        }
    }

    @ViewBuilder private func sections(_ overview: SpendingOverview) -> some View {
        if state.isStale {
            OfflineNote(tr("spo_updated_at", ["time": DateText.time(overview.fetchedAt, timeZone: .current)]))
        }
        if overview.isEmpty {
            EmptyState(
                illustration: Illustration(Icon.stats, satellites: [Icon.plane, Icon.coins]),
                title: tr("spo_empty", ["period": state.rangeLabel.lowercased()])
            )
        } else {
            if let totals = state.totals, let currency = state.currency {
                PaidSummaryCard(
                    totals: totals, currencies: state.currencies,
                    bars: SpendingChartBars.make(overview, period: state.period, range: state.range, currency: currency),
                    onCurrency: { onIntent(.selectCurrency($0)) }
                )
            }
            TravelTiles(travel: overview.travel)
            categories(overview)
            SectionHeader(tr("spo_by_trip")) {
                Text(tr("spo_trip_count", ["n": String(overview.trips.count)])).typeStyle(.label).foregroundStyle(AppColor.onSurfaceMuted)
            }
            ForEach(overview.trips) { trip in
                TripSpendingRow(trip: trip) { onIntent(.openTrip(trip.tripId)) }
            }
        }
    }

    @ViewBuilder private func categories(_ overview: SpendingOverview) -> some View {
        let shares = overview.byCategory.filter { $0.currency == state.currency }
        if !shares.isEmpty {
            let total = shares.reduce(Int64(0)) { $0 + $1.myShare }
            SectionHeader(tr("spo_by_category")) {
                Text(tr("spo_my_share")).typeStyle(.label).foregroundStyle(AppColor.onSurfaceMuted)
            }
            GroupedSection {
                ForEach(shares) { share in
                    CategoryShareRow(share: share, total: total)
                    if share.id != shares.last?.id { RowDivider() }
                }
            }
        }
    }
}

#Preview("Content") { SpendingOverviewScreen(state: StatsPreviewData.content, onIntent: { _ in }) }
#Preview("Offline cache") { SpendingOverviewScreen(state: StatsPreviewData.stale, onIntent: { _ in }) }
#Preview("Empty") { SpendingOverviewScreen(state: StatsPreviewData.empty, onIntent: { _ in }) }
#Preview("Offline, no cache") { SpendingOverviewScreen(state: StatsPreviewData.offlineNoCache, onIntent: { _ in }) }
#Preview("Loading") { SpendingOverviewScreen(state: SpendingOverviewUiState(), onIntent: { _ in }) }
