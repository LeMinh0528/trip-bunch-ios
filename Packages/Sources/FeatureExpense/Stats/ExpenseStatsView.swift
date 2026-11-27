import CoreModel
import DesignSystem
import ExpenseDomain
import SwiftUI

/// SCR-013 entry.
struct ExpenseStatsView: View {
    @StateObject private var viewModel: ExpenseStatsViewModel
    @Environment(\.openURL) private var openURL
    @State private var snackbar: SnackbarMessage?

    init(viewModel: @autoclosure @escaping () -> ExpenseStatsViewModel) {
        _viewModel = StateObject(wrappedValue: viewModel())
    }

    var body: some View {
        ExpenseStatsScreen(state: viewModel.state, onIntent: viewModel.send)
            .snackbar($snackbar)
            .task { await viewModel.observe() }
            .task {
                for await effect in viewModel.effects.stream() {
                    switch effect {
                    case .openURL(let url): openURL(url)
                    case .snackbar(let text, let retry):
                        if retry {
                            snackbar = SnackbarMessage(text, style: .error, actionTitle: tr("action_retry")) {
                                viewModel.send(.exportPdf)
                            }
                        } else {
                            snackbar = SnackbarMessage(text, style: .error)
                        }
                    }
                }
            }
    }
}

struct ExpenseStatsScreen: View {
    let state: ExpenseStatsUiState
    let onIntent: (ExpenseStatsIntent) -> Void

    var body: some View {
        VStack(spacing: 0) {
            ScreenBody { content }
            ExportFooter(state: state, onIntent: onIntent)
        }
        .topBar(tr("sta_title"))
    }

    @ViewBuilder private var content: some View {
        switch state.chart {
        case .loading: LoadingState()
        case .offline: OfflineNote(tr("sta_need_network"))
        case .failed:
            BlockError(title: tr("sta_err_chart"), message: tr("err_block_server_body")) { onIntent(.retryChart) }
        case .loaded(let stats) where stats.expenseCount == 0:
            EmptyState(illustration: Illustration(.emptyExpenses), title: tr("sta_empty"))
        case .loaded(let stats):
            StatsCharts(stats: stats, tripStart: state.trip?.startDate, tripEnd: state.trip?.endDate)
        }
    }
}

#Preview("Content") {
    NavigationStack { ExpenseStatsScreen(state: ExpenseStatsPreviewData.content, onIntent: { _ in }) }
}

#Preview("Offline") {
    NavigationStack { ExpenseStatsScreen(state: ExpenseStatsPreviewData.offline, onIntent: { _ in }) }
}

#Preview("Chart error · PDF generating") {
    NavigationStack { ExpenseStatsScreen(state: ExpenseStatsPreviewData.failedGenerating, onIntent: { _ in }) }
}

#if DEBUG
#Preview("Long trip · 14 days") {
    NavigationStack { ExpenseStatsScreen(state: ExpenseStatsPreviewData.days(14), onIntent: { _ in }) }
}

#Preview("Very long trip · 40 days") {
    NavigationStack { ExpenseStatsScreen(state: ExpenseStatsPreviewData.days(40), onIntent: { _ in }) }
}
#endif
