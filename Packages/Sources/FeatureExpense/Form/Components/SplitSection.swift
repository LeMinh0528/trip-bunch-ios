import CoreModel
import CoreModelUI
import Money
import DesignSystem
import SwiftUI
import TripDomain

/// "Cách chia": Chia đều / Một người / Tuỳ chỉnh (Số tiền / Phần trăm / Số phần) with the live preview.
struct SplitSection: View {
    let state: ExpenseFormUiState
    let onIntent: (ExpenseFormIntent) -> Void

    var body: some View {
        FieldLabel(tr("exf_field_split"))
        SegmentedControl(
            options: [tr("exf_split_equal"), tr("exf_split_one_person"), tr("exf_split_custom")],
            selection: Binding(get: { state.splitMode.rawValue },
                               set: { onIntent(.setSplitMode(ExpenseFormUiState.SplitMode(rawValue: $0) ?? .equal)) })
        )
        if state.splitMode == .custom {
            SegmentedControl(
                options: [tr("exf_split_exact"), tr("exf_split_percent"), tr("exf_split_shares")],
                selection: Binding(get: { state.customMode.rawValue },
                                   set: { onIntent(.setCustomMode(ExpenseFormUiState.CustomMode(rawValue: $0) ?? .exact)) }),
                isSmall: true
            )
        }
        if state.splitMode == .one { HelpText(tr("exf_split_one_hint")) }
        GroupedSection {
            let members = state.members.filter(\.isActive)
            ForEach(members) { member in
                SplitMemberRow(member: member, state: state, onIntent: onIntent)
                if member.id != members.last?.id { RowDivider() }
            }
        }
        StatusBar(status: state.preview.status)
        if let error = state.preview.splitError { FieldError(error) }
    }
}

private struct SplitMemberRow: View {
    let member: TripMember
    let state: ExpenseFormUiState
    let onIntent: (ExpenseFormIntent) -> Void

    var body: some View {
        HStack(spacing: Spacing.md) {
            switch state.splitMode {
            case .equal:
                Button { onIntent(.toggleParticipant(member.id)) } label: {
                    CheckboxIndicator(isOn: state.participants.contains(member.id))
                }
                .buttonStyle(.plain)
            case .one:
                Button { onIntent(.setOnePerson(member.id)) } label: {
                    RadioIndicator(isOn: state.onePerson == member.id)
                }
                .buttonStyle(.plain)
            case .custom:
                MemberAvatar(name: member.displayName, seed: member.id.rawValue, size: .small,
                             isPlaceholder: member.isPlaceholder)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(ExpenseText.displayName(member)).typeStyle(.bodyMedium).foregroundStyle(AppColor.onSurface)
                if state.splitMode == .custom && state.customMode != .exact, let line = state.preview.lines[member.id] {
                    Text(MoneyFormat.string(Money(line.amount, state.currency))).typeStyle(.bodySmall)
                        .foregroundStyle(AppColor.onSurfaceVariant)
                }
            }
            Spacer(minLength: Spacing.sm)
            trailing
        }
        .frame(minHeight: TouchTarget.row)
        .contentShape(Rectangle())
        .onTapGesture {
            switch state.splitMode {
            case .equal: onIntent(.toggleParticipant(member.id))
            case .one: onIntent(.setOnePerson(member.id))
            case .custom: break
            }
        }
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder private var trailing: some View {
        if state.splitMode == .custom {
            // wireframe `.amt`: white box ≥ 84 wide, 6/10 padding, 8pt corners, outline-variant border, right-aligned
            // figures, unit (% / phần) muted inside; whole-unit amounts grouped as typed.
            let grouped = state.customMode == .exact && Currency.exponent(state.currency) == 0
            HStack(spacing: 2) {
                TextField("0", text: Binding(
                    get: {
                        let raw = state.customInputs[member.id] ?? ""
                        return grouped ? MoneyFormat.groupedDigits(raw) : raw
                    },
                    set: { onIntent(.setCustomInput(member.id, grouped ? $0.filter(\.isNumber) : $0)) }
                ))
                .keyboardType(.decimalPad)
                .multilineTextAlignment(.trailing)
                .typeStyle(.bodyMedium)
                .monospacedDigit()
                .accessibilityLabel(member.displayName)
                if state.customMode != .exact {
                    Text(tr(state.customMode == .percent ? "exf_split_unit_percent" : "exf_split_unit_shares"))
                        .typeStyle(.bodyMedium).foregroundStyle(AppColor.onSurfaceVariant)
                }
            }
            .padding(.vertical, 6)
            .padding(.horizontal, 10)
            .frame(minWidth: 84, maxWidth: 120)
            .fixedSize(horizontal: true, vertical: false)
            .background(AppColor.card, in: RoundedRectangle(cornerRadius: Radius.sm))
            .overlay(RoundedRectangle(cornerRadius: Radius.sm).strokeBorder(AppColor.outlineVariant, lineWidth: 1))
        } else if let line = state.preview.lines[member.id] {
            // "$8.34 · 211.836đ": original amount, base amount when the currencies differ.
            let amount = MoneyFormat.string(Money(line.amount, state.currency))
            Text(state.needsFx
                 ? tr("common_dot_join", ["a": amount, "b": MoneyFormat.string(Money(line.amountBase, state.base))])
                 : amount)
                .typeStyle(.bodyMedium).monospacedDigit().foregroundStyle(AppColor.onSurfaceVariant).lineLimit(1)
        } else {
            MoneyText(Money(0, state.currency), style: .bodySmall)
        }
    }
}

/// Amber "Còn lại …" / green "Đã chia đủ" bar, always visible in custom mode.
private struct StatusBar: View {
    let status: ExpenseFormUiState.Preview.Status

    var body: some View {
        switch status {
        case .none: EmptyView()
        case .incomplete(let text): bar(text, background: AppColor.warningContainer, foreground: AppColor.warning)
        case .complete(let text): bar(text, background: AppColor.successContainer.opacity(0.45), foreground: AppColor.success)
        }
    }

    /// wireframe `.remain`: 12/500 line, 8/12 padding, 8pt corners; amber while short, green when it adds up.
    private func bar(_ text: String, background: Color, foreground: Color) -> some View {
        Text(text)
            .typeStyle(.labelMedium)
            .foregroundStyle(foreground)
            .padding(.vertical, Spacing.sm)
            .padding(.horizontal, Spacing.md)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(background, in: RoundedRectangle(cornerRadius: Radius.sm))
            .accessibilityAddTraits(.updatesFrequently)
    }
}
