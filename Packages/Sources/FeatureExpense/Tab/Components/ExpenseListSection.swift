import CoreModel
import CoreModelUI
import DesignSystem
import ExpenseDomain
import SwiftUI
import TripDomain

/// "Mọi khoản chi": filter chips + list grouped by day (trip timezone), newest first.
struct ExpenseListSection: View {
    let state: ExpenseTabUiState
    let onIntent: (ExpenseTabIntent) -> Void

    var body: some View {
        SectionHeader(tr("ext_section_expenses"))
        FilterChips(state: state, onIntent: onIntent)
        let days = state.expenseDays
        if days.isEmpty {
            EmptyState(illustration: Illustration(.emptyExpenses), title: tr("ext_filter_empty")) {
                GhostButton(tr("ext_filter_clear")) { onIntent(.clearFilters) }
            }
        } else if let trip = state.trip {
            ForEach(days) { day in
                Text(day.title).typeStyle(.titleSmall).foregroundStyle(AppColor.onSurfaceVariant)
                    .padding(.top, Spacing.xs)
                    .padding(.horizontal, Spacing.xs)
                    .accessibilityAddTraits(.isHeader)
                GroupedSection {
                    ForEach(day.items) { expense in
                        Button { onIntent(.openExpense(expense)) } label: { row(expense, trip: trip) }
                            .buttonStyle(.plain)
                        if expense.id != day.items.last?.id { RowDivider() }
                    }
                }
            }
        }
    }

    private func row(_ expense: Expense, trip: Trip) -> some View {
        ExpenseRow(
            category: expense.category, isTransfer: expense.isTransfer, title: expense.title, amount: expense.amount,
            meta: ExpenseText.meta(expense, members: state.members),
            myDelta: ExpenseText.myDelta(expense, me: trip.myMemberId, base: trip.baseCurrency),
            isRejected: expense.syncStatus == .rejected
        ) {
            if expense.isTransfer { Tag(tr("ext_kind_transfer")) }
            SyncBadge(expense.syncStatus)
            if let reason = expense.rejectReason, expense.syncStatus == .rejected {
                Text(reason.label).typeStyle(.bodySmall).foregroundStyle(AppColor.onSurfaceVariant)
            }
        }
    }
}

private struct FilterChips: View {
    let state: ExpenseTabUiState
    let onIntent: (ExpenseTabIntent) -> Void

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: Spacing.sm) {
                if let category = state.filter.category {
                    Chip(category.label, isSelected: true, trailingIcon: Icon.close) { onIntent(.setCategory(nil)) }
                } else {
                    Chip(tr("flt_category"), trailingIcon: Icon.chevronDown) { onIntent(.showSheet(.categoryFilter)) }
                }
                Chip(
                    state.filter.payer.map { ExpenseText.name($0, in: state.members) } ?? tr("ext_filter_payer"),
                    isSelected: state.filter.payer != nil, trailingIcon: Icon.chevronDown
                ) { onIntent(.showSheet(.payerFilter)) }
                Chip(tr("ext_filter_involves_me"), isSelected: state.filter.involvesMe) { onIntent(.toggleInvolvesMe) }
            }
        }
    }
}

/// Short sheet choosing one payer (or anyone).
struct PayerFilterSheet: View {
    let members: [TripMember]
    let selected: MemberID?
    let onSelect: (MemberID?) -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Spacing.md) {
                SheetTitle(tr("ext_filter_payer"))
                MemberPickerList(
                    members: members, marks: .radio(selected: selected), allTitle: tr("ext_filter_payer_all"),
                    onSelect: { onSelect($0?.id) }
                ) { Text(ExpenseText.displayName($0)).typeStyle(.bodyMedium).foregroundStyle(AppColor.onSurface) }
            }
            .padding(Spacing.lg)
        }
    }
}
