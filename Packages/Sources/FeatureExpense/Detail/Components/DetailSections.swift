import CoreModel
import CoreModelUI
import DesignSystem
import ExpenseDomain
import SwiftUI
import TripDomain

/// Tags, date, sync badge, big original amount, fx line.
struct DetailHeader: View {
    let expense: Expense
    let trip: Trip
    let onOpenSync: () -> Void

    var body: some View {
        HStack(spacing: Spacing.sm) {
            if expense.isTransfer { Tag(tr("exd_kind_transfer")) } else { Tag((expense.category ?? .other).label) }
            Text(DateText.dayMonthTime(expense.spentAt, timeZone: trip.timeZone))
                .typeStyle(.caption).foregroundStyle(AppColor.onSurfaceMuted)
            Spacer()
            Button(action: onOpenSync) { SyncBadge(expense.syncStatus, showsSynced: true) }
                .buttonStyle(.plain)
                .disabled(expense.syncStatus != .rejected)
        }
        if let reason = expense.rejectReason, expense.syncStatus == .rejected {
            Text(reason.label).typeStyle(.caption).foregroundStyle(AppColor.negative)
        }
        MoneyText(expense.amount, style: .amountLarge)
        if expense.amount.currency != trip.baseCurrency {
            Text(tr("exd_fx_line", [
                "rate": tr("exf_fx_line", [
                    "currency": expense.amount.currency.rawValue, "rate": expense.fxRate.description,
                    "base": trip.baseCurrency.rawValue,
                ]),
                "source": sourceLabel,
                "amount": MoneyFormat.string(Money(expense.amountBase, trip.baseCurrency)),
            ]))
            .typeStyle(.caption).foregroundStyle(AppColor.onSurfaceMuted)
        }
    }

    private var sourceLabel: String {
        switch expense.fxSource {
        case .trip: tr("exf_fx_from_trip")
        case .reference(let date): tr("exf_fx_reference", ["date": DateText.dayMonth(date)])
        case .manual, .sameCurrency: tr("exf_fx_manual")
        }
    }
}

/// Payers and the split table: "{name}: {input}, chịu {amount}".
struct DetailPeople: View {
    let expense: Expense
    let members: [TripMember]

    var body: some View {
        SectionHeader(tr(expense.isTransfer ? "exf_transfer_from" : "exd_payers"))
        GroupedSection { rows(expense.payers, showsInput: false) }
        SectionHeader(expense.isTransfer ? tr("exf_transfer_to")
            : tr("common_dot_join", ["a": methodLabel, "b": tr("exd_splits", ["n": String(expense.splits.count)])]))
        GroupedSection { rows(expense.splits, showsInput: true) }
    }

    @ViewBuilder
    private func rows(_ shares: [ExpenseShare], showsInput: Bool) -> some View {
        ForEach(shares, id: \.memberId) { share in
            let member = members.first { $0.id == share.memberId }
            HStack(spacing: Spacing.md) {
                MemberAvatar(name: member?.displayName ?? "", seed: share.memberId.rawValue, size: .small,
                             isPlaceholder: member?.isPlaceholder ?? false)
                Text(member?.displayName ?? tr("mem_deleted_user")).typeStyle(.body)
                if showsInput, let input = inputText(share) {
                    Text(input).typeStyle(.caption).foregroundStyle(AppColor.onSurfaceMuted)
                }
                Spacer()
                MoneyText(Money(share.amount, expense.amount.currency), style: .bodyStrong)
            }
            .frame(minHeight: TouchTarget.row)
            .accessibilityElement(children: .combine)
            if share.memberId != shares.last?.memberId { RowDivider() }
        }
    }

    private var methodLabel: String {
        switch expense.splitMethod {
        case .equal: tr(expense.splits.count == 1 ? "exf_split_one_person" : "exf_split_equal")
        case .exact: tr("exf_split_exact")
        case .percent: tr("exf_split_percent")
        case .shares: tr("exf_split_shares")
        }
    }

    private func inputText(_ share: ExpenseShare) -> String? {
        guard let value = share.inputValue?.description else { return nil }
        switch expense.splitMethod {
        case .percent: return tr("exd_split_input_percent", ["value": value])
        case .shares: return tr("exd_split_input_shares", ["value": value])
        default: return nil
        }
    }
}

/// "Minh tạo · Ghi chú: …".
struct DetailFooterInfo: View {
    let expense: Expense
    let members: [TripMember]

    var body: some View {
        let creator = tr("exd_created_by", ["name": ExpenseText.name(expense.createdBy, in: members)])
        Text(expense.note.map { tr("common_dot_join", ["a": creator, "b": tr("exd_note", ["note": $0])]) } ?? creator)
            .typeStyle(.caption)
            .foregroundStyle(AppColor.onSurfaceMuted)
            .padding(.top, Spacing.sm)
    }
}

/// "Lịch sử sửa" with its own E6 states.
struct RevisionsBlock: View {
    let revisions: ExpenseDetailUiState.Revisions
    let timeZone: TimeZone
    let onRetry: () -> Void

    var body: some View {
        SectionHeader(tr("exd_revisions"))
        switch revisions {
        case .loading: ProgressView().frame(maxWidth: .infinity)
        case .offline: OfflineNote(tr("exd_revisions_need_network"))
        case .failed: BlockError(title: tr("exd_err_revisions"), message: tr("err_block_server_body"), onRetry: onRetry)
        case .loaded(let list) where list.isEmpty:
            Text(tr("exd_revisions_empty")).typeStyle(.caption).foregroundStyle(AppColor.onSurfaceMuted)
        case .loaded(let list):
            ForEach(list) { revision in
                ForEach(revision.changes, id: \.field) { change in
                    Label(tr("exd_revision_row", [
                        "actor": revision.actorName, "field": fieldName(change.field), "old": change.old, "new": change.new,
                        "time": DateText.time(revision.createdAt, timeZone: timeZone),
                    ]), systemImage: Icon.history)
                    .typeStyle(.caption)
                    .foregroundStyle(AppColor.onSurfaceMuted)
                }
            }
        }
    }

    private func fieldName(_ field: String) -> String {
        switch field {
        case "amount": tr("exd_field_amount")
        case "title": tr("exd_field_title")
        default: tr("exd_field_other")
        }
    }
}
