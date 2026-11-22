import CoreModel
import CoreModelUI
import DesignSystem
import ExpenseDomain
import SwiftUI

/// SCR-011 entry (presented modally by the App: X closes, no swipe-to-dismiss).
struct ExpenseFormView: View {
    @StateObject private var viewModel: ExpenseFormViewModel
    private let navigation: ExpenseNavigation
    @State private var snackbar: SnackbarMessage?

    init(viewModel: @autoclosure @escaping () -> ExpenseFormViewModel, navigation: ExpenseNavigation) {
        _viewModel = StateObject(wrappedValue: viewModel())
        self.navigation = navigation
    }

    var body: some View {
        ExpenseFormScreen(state: viewModel.state, onIntent: viewModel.send)
            .snackbar($snackbar)
            .interactiveDismissDisabled()
            .task { await viewModel.observe() }
            .task {
                for await effect in viewModel.effects.stream() {
                    switch effect {
                    case .close: navigation.close()
                    case .snackbar(let text): snackbar = SnackbarMessage(text, style: .error)
                    }
                }
            }
    }
}

struct ExpenseFormScreen: View {
    let state: ExpenseFormUiState
    let onIntent: (ExpenseFormIntent) -> Void

    var body: some View {
        Group {
            switch state.phase {
            case .loading: LoadingState().frame(maxHeight: .infinity, alignment: .top)
            case .unavailable:
                EmptyState(
                    illustration: Illustration(Icon.receipt), title: tr("exf_err_unavailable_title"),
                    message: tr("exf_err_unavailable_body")
                ) { GhostButton(tr("action_back")) { onIntent(.close) } }
            case .content: form
            }
        }
        .background(AppColor.background)
        .topBar(tr(state.isEdit ? "exf_title_edit" : "exf_title_add"))
        .closeButton { onIntent(.close) }
        .sheet(isPresented: sheet(.currency)) {
            CurrencyPickerSheet(
                title: tr("exf_field_amount"), selected: state.currency,
                onSelect: { onIntent(.setCurrency($0)) }, onClose: { onIntent(.dismissSheet) }
            )
            .fullHeightSheet()
        }
        .sheet(isPresented: sheet(.category)) {
            CategoryPickerSheet(
                selected: state.category, onSelect: { if let category = $0 { onIntent(.setCategory(category)) } },
                onClose: { onIntent(.dismissSheet) }
            )
            .fullHeightSheet()
        }
        .sheet(isPresented: sheet(.payer)) {
            MemberPickerSheet(members: state.members, selected: state.payer) { onIntent(.setPayer($0)) }.shortSheet()
        }
        .sheet(isPresented: sheet(.receiver)) {
            MemberPickerSheet(members: state.members, selected: state.receiver) { onIntent(.setReceiver($0)) }.shortSheet()
        }
    }

    private var form: some View {
        VStack(spacing: 0) {
            ScreenBody {
                SegmentedControl(
                    options: [tr("exf_kind_expense"), tr("exf_kind_transfer")],
                    selection: Binding(get: { state.kind == .expense ? 0 : 1 },
                                       set: { onIntent(.setKind($0 == 0 ? .expense : .transfer)) })
                )
                if state.kind == .transfer { HelpText(tr("exf_kind_transfer_hint")) }
                FormField(
                    tr("exf_field_title"), placeholder: tr("exf_title_placeholder"),
                    text: Binding(get: { state.title }, set: { onIntent(.setTitle($0)) }), maxLength: 100
                )
                AmountField(
                    tr("exf_field_amount"), text: Binding(get: { state.amountText }, set: { onIntent(.setAmount($0)) }),
                    currency: state.currency, error: state.preview.amountError,
                    onCurrencyTap: { onIntent(.showSheet(.currency)) }
                )
                if state.needsFx { FxCard(state: state, onIntent: onIntent) }
                if state.kind == .expense {
                    CategoryQuickRow(
                        selected: state.category, onSelect: { onIntent(.setCategory($0)) },
                        onShowAll: { onIntent(.showSheet(.category)) }
                    )
                }
                PeopleSection(state: state, onIntent: onIntent)
                if state.kind == .expense { SplitSection(state: state, onIntent: onIntent) }
                TextAreaField(
                    tr("exf_note"), placeholder: tr("exf_note"),
                    text: Binding(get: { state.note }, set: { onIntent(.setNote($0)) }), maxLength: 1000
                )
            }
            StickyFooter {
                PrimaryButton(tr("exf_save"), isLoading: state.isSaving) { onIntent(.save) }
                    .disabled(!state.preview.canSave)
            }
        }
    }

    private func sheet(_ sheet: ExpenseFormUiState.Sheet) -> Binding<Bool> {
        Binding(get: { state.sheet == sheet }, set: { if !$0 { onIntent(.dismissSheet) } })
    }
}

/// Date + payer (expense) or giver + receiver (transfer).
private struct PeopleSection: View {
    let state: ExpenseFormUiState
    let onIntent: (ExpenseFormIntent) -> Void

    var body: some View {
        GroupedSection {
            DatePicker(
                selection: Binding(get: { state.spentAt }, set: { onIntent(.setSpentAt($0)) }),
                displayedComponents: [.date, .hourAndMinute]
            ) {
                Label(tr("exf_field_spent_at"), systemImage: Icon.calendar).typeStyle(.body)
            }
            .environment(\.timeZone, state.trip?.timeZone ?? .current)
            .frame(minHeight: TouchTarget.row)
            RowDivider()
            if state.kind == .expense {
                pickerRow(tr("exf_payers"), icon: Icon.wallet, member: state.payer, sheet: .payer)
            } else {
                pickerRow(tr("exf_transfer_from"), icon: Icon.arrowUpRight, member: state.payer, sheet: .payer)
                RowDivider()
                pickerRow(tr("exf_transfer_to"), icon: Icon.arrowDownLeft, member: state.receiver, sheet: .receiver)
            }
        }
    }

    private func pickerRow(_ title: String, icon: String, member: MemberID?, sheet: ExpenseFormUiState.Sheet) -> some View {
        Button { onIntent(.showSheet(sheet)) } label: {
            ListRow(
                title: title,
                value: state.members.first { $0.id == member }.map(ExpenseText.displayName),
                leadingIcon: icon, showsChevron: true
            )
        }
        .buttonStyle(.plain)
    }
}

#Preview("New · VND") {
    NavigationStack { ExpenseFormScreen(state: ExpenseFormPreviewData.newVnd, onIntent: { _ in }) }
}

#Preview("USD · fx") {
    NavigationStack { ExpenseFormScreen(state: ExpenseFormPreviewData.usd, onIntent: { _ in }) }
}

#Preview("Custom · remaining") {
    NavigationStack { ExpenseFormScreen(state: ExpenseFormPreviewData.customIncomplete, onIntent: { _ in }) }
}

#Preview("Transfer") {
    NavigationStack { ExpenseFormScreen(state: ExpenseFormPreviewData.transfer, onIntent: { _ in }) }
}

#Preview("Unavailable") {
    NavigationStack { ExpenseFormScreen(state: ExpenseFormUiState(phase: .unavailable), onIntent: { _ in }) }
}
