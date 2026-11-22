import CoreModel
import CoreModelUI
import DesignSystem
import SwiftUI
import TripDomain

/// SCR-004 entry (create / edit). Presented modally by the App.
struct TripFormView: View {
    @StateObject private var viewModel: TripFormViewModel
    let navigation: TripsNavigation
    @State private var snackbar: SnackbarMessage?

    init(viewModel: @autoclosure @escaping () -> TripFormViewModel, navigation: TripsNavigation) {
        _viewModel = StateObject(wrappedValue: viewModel())
        self.navigation = navigation
    }

    var body: some View {
        TripFormScreen(state: viewModel.state, onIntent: viewModel.send)
            .snackbar($snackbar)
            .task { await viewModel.load() }
            .task { await viewModel.observeConnectivity() }
            .task {
                for await effect in viewModel.effects.stream() {
                    switch effect {
                    case .created(let id): navigation.tripCreated(id)
                    case .close: navigation.close()
                    case .error(let text): snackbar = SnackbarMessage(text, style: .error)
                    }
                }
            }
    }
}

struct TripFormScreen: View {
    let state: TripFormUiState
    let onIntent: (TripFormIntent) -> Void

    var body: some View {
        content
            .topBar(tr(state.isCreate ? "trf_title_create" : "trf_title_edit"))
            .closeButton { onIntent(.closeTapped) }
            .interactiveDismissDisabled()
            .confirmationDialog(
                tr("trf_discard_title"),
                isPresented: Binding(get: { state.isDiscardConfirmVisible }, set: { if !$0 { onIntent(.cancelDiscard) } }),
                titleVisibility: .visible
            ) {
                Button(tr("trf_discard_confirm"), role: .destructive) { onIntent(.confirmDiscard) }
                Button(tr("action_cancel"), role: .cancel) { onIntent(.cancelDiscard) }
            }
            .sheet(item: Binding(get: { state.sheet }, set: { if $0 == nil { onIntent(.dismissSheet) } })) { sheet in
                switch sheet {
                case .icon:
                    IconPickerSheet(selected: state.draft.icon, onSelect: { onIntent(.iconSelected($0)) }) {
                        onIntent(.dismissSheet)
                    }
                    .fullHeightSheet()
                case .currency:
                    CurrencyPickerSheet(
                        title: tr("trf_field_currency"), selected: state.draft.baseCurrency,
                        onSelect: { onIntent(.currencySelected($0)) }, onClose: { onIntent(.dismissSheet) }
                    )
                    .fullHeightSheet()
                }
            }
    }

    @ViewBuilder private var content: some View {
        if state.isLoading {
            LoadingState().frame(maxHeight: .infinity).background(AppColor.background)
        } else if state.notFound {
            ErrorState(title: tr("trf_err_not_found_title"), message: tr("trf_err_not_found_body"), retryTitle: tr("action_back")) {
                onIntent(.confirmDiscard)
            }
            .frame(maxHeight: .infinity)
            .background(AppColor.background)
        } else {
            VStack(spacing: 0) {
                ScreenBody { fields }
                StickyFooter {
                    if !state.isOnline { OfflineNote(tr("trf_error_offline")) }
                    PrimaryButton(tr(state.isCreate ? "trl_create_trip" : "trf_save"), isLoading: state.isSubmitting) {
                        onIntent(.save)
                    }
                    .disabled(!state.canSave)
                }
            }
        }
    }

    @ViewBuilder private var fields: some View {
        IconQuickRow(selected: state.draft.icon, onSelect: { onIntent(.iconSelected($0)) }) { onIntent(.openSheet(.icon)) }
        FormField(
            tr("trf_field_title"), placeholder: tr("trf_title_placeholder"),
            text: Binding(get: { state.draft.title }, set: { onIntent(.titleChanged($0)) }), maxLength: 100
        )
        TextAreaField(
            tr("trf_field_message"), placeholder: tr("trf_field_message_hint"),
            text: Binding(get: { state.draft.description }, set: { onIntent(.messageChanged($0)) }), maxLength: 2000
        )
        SelectField(
            tr("trf_field_currency"), value: currencyLabel, isLocked: state.currencyLocked
        ) { onIntent(.openSheet(.currency)) }
        if state.currencyLocked { HelpText(tr("trf_currency_locked")) }
        if state.isCreate {
            MembersBlock(state: state, onIntent: onIntent)
        }
        DetailsBlock(state: state, onIntent: onIntent)
    }

    private var currencyLabel: String {
        let code = state.draft.baseCurrency
        return tr("common_dot_join", ["a": code.rawValue, "b": CurrencyPickerSheet.name(code)])
    }
}

#Preview("Create") {
    NavigationStack { TripFormScreen(state: TripFormPreviewData.create, onIntent: { _ in }) }
}

#Preview("Create · details open, duplicate name") {
    NavigationStack { TripFormScreen(state: TripFormPreviewData.createDetails, onIntent: { _ in }) }
}

#Preview("Edit · currency locked") {
    NavigationStack { TripFormScreen(state: TripFormPreviewData.edit, onIntent: { _ in }) }
}

#Preview("Offline") {
    NavigationStack { TripFormScreen(state: TripFormPreviewData.offline, onIntent: { _ in }) }
}

#Preview("Loading") {
    NavigationStack { TripFormScreen(state: TripFormPreviewData.loading, onIntent: { _ in }) }
}

#Preview("Not found") {
    NavigationStack { TripFormScreen(state: TripFormPreviewData.notFound, onIntent: { _ in }) }
}
