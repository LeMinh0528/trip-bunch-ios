import CoreModel
import CoreModelUI
import Money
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
                .typeStyle(.bodySmall).foregroundStyle(AppColor.onSurfaceVariant)
            Spacer()
            Button(action: onOpenSync) { SyncBadge(expense.syncStatus, showsSynced: true) }
                .buttonStyle(.plain)
                .allowsHitTesting(expense.syncStatus == .rejected)  // not `.disabled`: it greyed "đã đồng bộ" out
        }
        if let reason = expense.rejectReason, expense.syncStatus == .rejected {
            Text(reason.label).typeStyle(.bodySmall).foregroundStyle(AppColor.error)
        }
        MoneyText(expense.amount, style: .displaySmall)
        if expense.amount.currency != trip.baseCurrency {
            Text(tr("exd_fx_line", [
                "currency": expense.amount.currency.rawValue,
                "rate": rateText,
                "source": sourceLabel,
                "amount_base": MoneyFormat.string(Money(expense.amountBase, trip.baseCurrency)),
            ]))
            .typeStyle(.bodySmall).foregroundStyle(AppColor.onSurfaceVariant)
        }
    }

    /// "25.400đ" for a whole rate into a whole-unit base (wireframe SCR-012), otherwise the plain decimal.
    private var rateText: String {
        let text = expense.fxRate.description
        guard Currency.exponent(trip.baseCurrency) == 0, let whole = Int64(text) else { return text }
        return MoneyFormat.string(Money(whole, trip.baseCurrency))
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
        // wireframe: the payer is a bare row (40pt avatar), the split a white list.
        GroupedSection(isBare: true) { rows(expense.payers, showsInput: false) }
        SectionHeader(expense.isTransfer ? tr("exf_transfer_to") : splitTitle)
        GroupedSection { rows(expense.splits, showsInput: true) }
    }

    @ViewBuilder
    private func rows(_ shares: [ExpenseShare], showsInput: Bool) -> some View {
        ForEach(shares, id: \.memberId) { share in
            let member = members.first { $0.id == share.memberId }
            HStack(spacing: Spacing.md) {
                MemberAvatar(name: member?.displayName ?? "", seed: share.memberId.rawValue, size: showsInput ? .small : .medium,
                             isPlaceholder: member?.isPlaceholder ?? false)
                Text(member?.displayName ?? tr("mem_deleted_user")).typeStyle(.bodyMedium)
                if showsInput, let input = inputText(share) {
                    Text(input).typeStyle(.bodySmall).foregroundStyle(AppColor.onSurfaceVariant)
                }
                Spacer()
                MoneyText(Money(share.amount, expense.amount.currency), style: .bodyMedium)
            }
            .frame(minHeight: TouchTarget.row)
            .accessibilityElement(children: .combine)
            if share.memberId != shares.last?.memberId { RowDivider() }
        }
    }

    /// "Chia đều cho 3 người" / "Lan chịu toàn bộ" (exd_split_*_n, exd_split_one).
    private var splitTitle: String {
        let n = String(expense.splits.count)
        if expense.splits.count == 1, let only = expense.splits.first {
            return tr("exd_split_one", ["name": ExpenseText.name(only.memberId, in: members)])
        }
        switch expense.splitMethod {
        case .equal: return tr("exd_split_equal_n", ["n": n])
        case .exact: return tr("exd_split_exact_n", ["n": n])
        case .percent: return tr("exd_split_percent_n", ["n": n])
        case .shares: return tr("exd_split_shares_n", ["n": n])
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
            .typeStyle(.bodySmall)
            .foregroundStyle(AppColor.onSurfaceVariant)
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
            Text(tr("exd_revisions_empty")).typeStyle(.bodySmall).foregroundStyle(AppColor.onSurfaceVariant)
        case .loaded(let list):
            ForEach(list) { revision in
                ForEach(revision.changes, id: \.field) { change in
                    Label(tr("exd_revision_row", [
                        "actor": revision.actorName, "field": fieldName(change.field), "old": change.old, "new": change.new,
                        "time": DateText.time(revision.createdAt, timeZone: timeZone),
                    ]), systemImage: Icon.history)
                    .typeStyle(.bodySmall)
                    .foregroundStyle(AppColor.onSurfaceVariant)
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
