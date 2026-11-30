import CoreModel
import CoreModelUI
import DesignSystem
import ItineraryDomain
import SwiftUI

/// SCR-007 entry: modal form (X close, no swipe-to-dismiss).
struct PlaceFormView: View {
    @StateObject private var viewModel: PlaceFormViewModel
    let navigation: ItineraryNavigation
    @State private var snackbar: SnackbarMessage?

    init(viewModel: @autoclosure @escaping () -> PlaceFormViewModel, navigation: ItineraryNavigation) {
        _viewModel = StateObject(wrappedValue: viewModel())
        self.navigation = navigation
    }

    var body: some View {
        PlaceFormScreen(state: viewModel.state, onIntent: viewModel.send)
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

struct PlaceFormScreen: View {
    let state: PlaceFormUiState
    let onIntent: (PlaceFormIntent) -> Void

    var body: some View {
        VStack(spacing: 0) {
            switch state.phase {
            case .loading: LoadingState().frame(maxHeight: .infinity, alignment: .top).contentTray()
            case .missing:
                ErrorState(title: tr("plc_err_deleted_title"), message: tr("plc_err_deleted_body"),
                           retryTitle: tr("action_back")) { onIntent(.close) }
                    .frame(maxWidth: .infinity, maxHeight: .infinity).contentTray()
            case .content:
                ScreenBody { form }
                footer
            }
        }
        .background(AppColor.headerBand.ignoresSafeArea())
        // wireframe SCR-007: the destination is the bar subtitle "Ngày 2 ⌄" (Owner taps it to change).
        .topBar(tr(state.titleKey)) {
            if state.isOwner { TargetMenu(state: state, label: targetLabel, onIntent: onIntent) } else { Text(targetLabel) }
        }
        .closeButton { onIntent(.close) }
        .sheet(isPresented: Binding(get: { state.isCategorySheetOpen }, set: { if !$0 { onIntent(.closeCategorySheet) } })) {
            CategoryPickerSheet(selected: state.category, onSelect: { if let category = $0 { onIntent(.setCategory(category)) } },
                                onClose: { onIntent(.closeCategorySheet) })
                .fullHeightSheet()
        }
        .sheet(isPresented: Binding(get: { state.currencyPickerLine != nil }, set: { if !$0 { onIntent(.closeCurrency) } })) {
            CurrencyPickerSheet(
                title: tr("psr_field_cost"),
                selected: state.costs.first { $0.id == state.currencyPickerLine }?.currency ?? state.baseCurrency,
                frequent: state.frequentCurrencies,
                onSelect: { onIntent(.pickCurrency($0)) }, onClose: { onIntent(.closeCurrency) }
            )
            .fullHeightSheet()
        }
        .tripDialog(isPresented: Binding(get: { state.isDiscardConfirmVisible }, set: { _ in })) {
            .discardChanges(
                title: tr(state.isEdit ? "form_discard_title_edit" : "psr_discard_title"),
                onKeep: { onIntent(.cancelDiscard) }, onDiscard: { onIntent(.confirmDiscard) }
            )
        }
        .tripDialog(isPresented: Binding(get: { state.isConfirmingDelete }, set: { if !$0 { onIntent(.cancelDelete) } })) {
            TripDialog(
                kind: .danger, icon: Icon.delete, title: tr("psr_delete_budget_confirm"),
                primary: .init(tr("psr_delete_budget_item"), isDestructive: true) { onIntent(.confirmDelete) },
                cancel: .init(tr("action_cancel")) { onIntent(.cancelDelete) }
            )
        }
    }

    private var targetLabel: String {
        guard let day = state.days.first(where: { $0.id == state.target }) else { return tr("psr_target_wishlist") }
        return tr("iti_day_label", ["n": String(day.index)])
    }

    @ViewBuilder private var form: some View {
        if state.canChooseKind {
            SegmentedControl(
                options: [tr("psr_mode_item"), tr("psr_mode_budget_item")],
                selection: Binding(get: { state.isBudgetItem ? 1 : 0 }, set: { onIntent(.setKind($0 == 1 ? .budgetItem : .place)) })
            )
        }
        if state.isBudgetItem {
            HelpText(tr("psr_budget_item_info"))  // wireframe SCR-007 "Mục ngân sách"
            FormField(tr("psr_field_name"), placeholder: tr("psr_budget_item_hint"),
                      text: bind(state.name) { .setName($0) }, maxLength: 200)
        } else {
            PlaceFields(state: state, onIntent: onIntent)
        }
        CostLinesSection(state: state, onIntent: onIntent)
        if state.isEdit && state.isBudgetItem {
            TextButton(tr("psr_delete_budget_item"), icon: Icon.delete) { onIntent(.requestDelete) }
        }
    }

    private var footer: some View {
        StickyFooter {
            if state.isLocked { OfflineNote(tr("psr_locked_hint")) }
            PrimaryButton(tr("psr_save"), isLoading: state.isSaving) { onIntent(.save) }
                .disabled(!state.canSave)
        }
    }

    private func bind(_ value: String, _ intent: @escaping (String) -> PlaceFormIntent) -> Binding<String> {
        Binding(get: { value }, set: { onIntent(intent($0)) })
    }
}

/// Owner picks the destination: a day or the Wishlist (budget items: days only).
private struct TargetMenu: View {
    let state: PlaceFormUiState
    let label: String
    let onIntent: (PlaceFormIntent) -> Void

    var body: some View {
        Menu {
            if !state.isBudgetItem {
                Button(tr("psr_target_wishlist")) { onIntent(.setTarget(nil)) }
            }
            ForEach(state.days) { day in
                Button(ItineraryText.dayRow(day)) { onIntent(.setTarget(day.id)) }
            }
        } label: {
            HStack(spacing: 2) {
                Text(label)
                Image(systemName: Icon.chevronDown).font(.system(size: 10, weight: .semibold))
            }
            .frame(minHeight: 20)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(tr("psr_target_label"))
        .accessibilityValue(label)
    }
}

#Preview("Owner · day") { NavigationStack { PlaceFormScreen(state: PreviewData.placeFormOwnerDay, onIntent: { _ in }) } }
#Preview("Participant · Wishlist") { NavigationStack { PlaceFormScreen(state: PreviewData.placeFormParticipant, onIntent: { _ in }) } }
#Preview("Budget item") { NavigationStack { PlaceFormScreen(state: PreviewData.placeFormBudgetItem, onIntent: { _ in }) } }
#Preview("Wishlist · start sheet") {
    NavigationStack { PlaceFormScreen(state: PreviewData.placeFormWishlistSheet(.start), onIntent: { _ in }) }
}
#Preview("Wishlist · duration sheet") {
    NavigationStack { PlaceFormScreen(state: PreviewData.placeFormWishlistSheet(.duration), onIntent: { _ in }) }
}
#Preview("Locked") { NavigationStack { PlaceFormScreen(state: PreviewData.placeFormLocked, onIntent: { _ in }) } }
