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
        let expenses = state.filteredExpenses
        if expenses.isEmpty {
            EmptyState(illustration: Illustration(Icon.search), title: tr("ext_filter_empty")) {
                GhostButton(tr("ext_filter_clear")) { onIntent(.clearFilters) }
            }
        } else if let trip = state.trip {
            ForEach(days(expenses, timeZone: trip.timeZone)) { day in
                Text(DateText.dayMonth(day.date)).typeStyle(.label).foregroundStyle(AppColor.onSurfaceMuted)
                    .padding(.top, Spacing.xs)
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
                Text(reason.label).typeStyle(.caption).foregroundStyle(AppColor.onSurfaceMuted)
            }
        }
    }

    private func days(_ expenses: [Expense], timeZone: TimeZone) -> [DayGroup] {
        let grouped = Dictionary(grouping: expenses) { LocalDate($0.spentAt, in: timeZone) }
        return grouped.keys.sorted(by: >).map { DayGroup(date: $0, items: grouped[$0] ?? []) }
    }
}

private struct DayGroup: Identifiable {
    let date: LocalDate
    let items: [Expense]
    var id: LocalDate { date }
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
            VStack(alignment: .leading, spacing: 0) {
                option(tr("ext_filter_payer_all"), isOn: selected == nil) { onSelect(nil) }
                ForEach(members) { member in
                    RowDivider()
                    option(ExpenseText.displayName(member), isOn: selected == member.id) { onSelect(member.id) }
                }
            }
            .padding(Spacing.lg)
        }
        .background(AppColor.surface)
    }

    private func option(_ title: String, isOn: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack {
                Text(title).typeStyle(.body).foregroundStyle(AppColor.onSurface)
                Spacer()
                RadioIndicator(isOn: isOn)
            }
            .frame(minHeight: TouchTarget.row)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }
}
