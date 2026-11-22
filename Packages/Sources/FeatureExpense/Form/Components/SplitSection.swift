import CoreModel
import CoreModelUI
import DesignSystem
import SwiftUI
import TripDomain

/// "Cách chia": Chia đều / Một người / Tuỳ chỉnh (Số tiền / Phần trăm / Số phần) with the live preview.
struct SplitSection: View {
    let state: ExpenseFormUiState
    let onIntent: (ExpenseFormIntent) -> Void

    var body: some View {
        FieldLabel(tr("exf_participants"))
        SegmentedControl(
            options: [tr("exf_split_equal"), tr("exf_split_one_person"), tr("exf_split_custom")],
            selection: Binding(get: { state.splitMode.rawValue },
                               set: { onIntent(.setSplitMode(ExpenseFormUiState.SplitMode(rawValue: $0) ?? .equal)) })
        )
        if state.splitMode == .custom {
            SegmentedControl(
                options: [tr("exf_split_exact"), tr("exf_split_percent"), tr("exf_split_shares")],
                selection: Binding(get: { state.customMode.rawValue },
                                   set: { onIntent(.setCustomMode(ExpenseFormUiState.CustomMode(rawValue: $0) ?? .exact)) })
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
                Text(ExpenseText.displayName(member)).typeStyle(.body).foregroundStyle(AppColor.onSurface)
                if state.splitMode == .custom && state.customMode != .exact, let line = state.preview.lines[member.id] {
                    Text(MoneyFormat.string(Money(line.amount, state.currency))).typeStyle(.caption)
                        .foregroundStyle(AppColor.onSurfaceMuted)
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
            HStack(spacing: Spacing.xs) {
                TextField("0", text: Binding(
                    get: { state.customInputs[member.id] ?? "" },
                    set: { onIntent(.setCustomInput(member.id, $0)) }
                ))
                .keyboardType(.decimalPad)
                .multilineTextAlignment(.trailing)
                .typeStyle(.bodyStrong)
                .frame(width: 96)
                .accessibilityLabel(member.displayName)
                if state.customMode != .exact {
                    Text(tr(state.customMode == .percent ? "exf_split_unit_percent" : "exf_split_unit_shares"))
                        .typeStyle(.caption).foregroundStyle(AppColor.onSurfaceMuted)
                }
            }
        } else if let line = state.preview.lines[member.id] {
            VStack(alignment: .trailing, spacing: 0) {
                MoneyText(Money(line.amount, state.currency), style: .label)
                if state.needsFx {
                    Text(MoneyFormat.string(Money(line.amountBase, state.base))).typeStyle(.caption)
                        .foregroundStyle(AppColor.onSurfaceMuted)
                }
            }
        } else {
            MoneyText(Money(0, state.currency), style: .caption)
        }
    }
}

/// Amber "Còn lại …" / green "Đã chia đủ" bar, always visible in custom mode.
private struct StatusBar: View {
    let status: ExpenseFormUiState.Preview.Status

    var body: some View {
        switch status {
        case .none: EmptyView()
        case .incomplete(let text): bar(text, icon: Icon.warning, background: AppColor.warningContainer, foreground: AppColor.onWarningContainer)
        case .complete(let text): bar(text, icon: Icon.check, background: AppColor.primaryContainer, foreground: AppColor.positive)
        }
    }

    private func bar(_ text: String, icon: String, background: Color, foreground: Color) -> some View {
        Label(text, systemImage: icon)
            .typeStyle(.label)
            .foregroundStyle(foreground)
            .padding(Spacing.md)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(background, in: RoundedRectangle(cornerRadius: Radius.md))
            .accessibilityAddTraits(.updatesFrequently)
    }
}
