import CoreModel
import CoreModelUI
import DesignSystem
import SettlementDomain
import SwiftUI
import TripDomain

/// SCR-014 entry.
struct BalanceBreakdownView: View {
    @StateObject private var viewModel: BalanceBreakdownViewModel
    private let navigation: ExpenseNavigation

    init(viewModel: @autoclosure @escaping () -> BalanceBreakdownViewModel, navigation: ExpenseNavigation) {
        _viewModel = StateObject(wrappedValue: viewModel())
        self.navigation = navigation
    }

    var body: some View {
        BalanceBreakdownScreen(state: viewModel.state, onIntent: viewModel.send)
            .task { await viewModel.observe() }
            .task {
                for await effect in viewModel.effects.stream() {
                    switch effect {
                    case .openExpense(let id): navigation.openDetail(viewModel.tripId, id)
                    }
                }
            }
    }
}

struct BalanceBreakdownScreen: View {
    let state: BalanceBreakdownUiState
    let onIntent: (BalanceBreakdownIntent) -> Void

    var body: some View {
        ScreenBody {
            if state.isLoading {
                LoadingState()
            } else if let content = state.content, let member = state.member, let trip = state.trip {
                header(member: member, content: content)
                BreakdownTotals(content: content)
                if content.items.isEmpty && content.settlements.isEmpty {
                    EmptyState(illustration: Illustration(.emptyExpenses), title: tr("bal_empty"))
                } else {
                    BreakdownList(content: content, memberId: member.id, members: state.members, timeZone: trip.timeZone) {
                        onIntent(.openExpense($0))
                    }
                }
            } else {
                ErrorState(title: tr("err_local_read_failed_title"), message: tr("err_local_read_failed_body"), onRetry: nil)
            }
        }
        .topBar(state.member?.displayName ?? "")
    }

    private func header(member: TripMember, content: BalanceBreakdownUiState.Content) -> some View {
        let balance = content.balance
        let caption: String = if member.isMe {
            tr(balance > 0 ? "ext_balance_owed_caption" : balance < 0 ? "ext_balance_owe_caption" : "ext_balance_zero_caption")
        } else {
            tr(balance > 0 ? "bal_member_owed" : balance < 0 ? "bal_member_owes" : "bal_member_zero", ["name": member.displayName])
        }
        return BalanceCard(caption: caption, balance: Money(balance, content.currency)) {
            MemberAvatar(name: member.displayName, seed: member.id.rawValue, isPlaceholder: member.isPlaceholder)
        }
    }
}

#Preview("Owes") {
    NavigationStack { BalanceBreakdownScreen(state: BalanceBreakdownPreviewData.lan, onIntent: { _ in }) }
}

#Preview("Me · settled payments") {
    NavigationStack { BalanceBreakdownScreen(state: BalanceBreakdownPreviewData.me, onIntent: { _ in }) }
}

#Preview("Empty") {
    NavigationStack { BalanceBreakdownScreen(state: BalanceBreakdownPreviewData.empty, onIntent: { _ in }) }
}
