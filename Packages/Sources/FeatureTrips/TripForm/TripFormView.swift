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
            // Dialogs are state-driven: each button (and the scrim = Huỷ) sends its intent; the ViewModel closes it.
            .tripDialog(isPresented: Binding(get: { state.isDiscardConfirmVisible }, set: { _ in })) {
                .discardChanges(
                    title: tr(state.isCreate ? "trf_discard_title" : "form_discard_title_edit"),
                    onKeep: { onIntent(.cancelDiscard) }, onDiscard: { onIntent(.confirmDiscard) }
                )
            }
            .tripDialog(isPresented: Binding(get: { state.shrink != nil }, set: { if !$0 { onIntent(.cancelShrink) } })) {
                shrinkDialog(state.shrink)
            }
            .tripDialog(isPresented: Binding(get: { !state.movedToWishlist.isEmpty }, set: { if !$0 { onIntent(.movedToWishlistSeen) } })) {
                TripDialog(
                    icon: Icon.heart, title: tr("trf_moved_to_wishlist", ["count": String(state.movedToWishlist.count)]),
                    message: state.movedToWishlist.joined(separator: "\n"), primary: nil,
                    cancel: .init(tr("action_ok")) { onIntent(.movedToWishlistSeen) }
                )
            }
            .sheet(item: Binding(get: { state.sheet }, set: { if $0 == nil { onIntent(.dismissSheet) } })) { sheet in
                switch sheet {
                case .icon:
                    IconPickerSheet(selected: state.draft.icon, color: state.draft.color, onSelect: { onIntent(.iconPicked($0)) }) {
                        onIntent(.dismissSheet)
                    }
                    .fullHeightSheet()
                case .currency:
                    CurrencyPickerSheet(
                        title: tr("trf_field_currency"), selected: state.draft.baseCurrency, frequent: state.frequentCurrencies,
                        onSelect: { onIntent(.currencySelected($0)) }, onClose: { onIntent(.dismissSheet) }
                    )
                    .fullHeightSheet()
                case .dates:
                    let today = LocalDate(Date(), in: TimeZone(identifier: state.draft.timezone) ?? .current)
                    DateRangeSheet(
                        start: state.draft.startDate, end: state.draft.endDate, today: today,
                        earliest: DateRangeSheet.earliestDate(today: today, savedStart: state.savedStartDate),
                        firstWeekday: Calendar.current.firstWeekday,
                        onDone: { onIntent(.datesChosen(start: $0, end: $1)) }, onClose: { onIntent(.dismissSheet) }
                    )
                    .fullHeightSheet()
                case .timezone:
                    TimezonePickerSheet(selected: state.draft.timezone, onSelect: { onIntent(.timezoneSelected($0)) }) {
                        onIntent(.dismissSheet)
                    }
                    .fullHeightSheet()
                }
            }
    }

    @ViewBuilder private var content: some View {
        if state.isLoading {
            LoadingState().frame(maxHeight: .infinity).contentTray()
        } else if state.notFound {
            ErrorState(title: tr("trf_err_not_found_title"), message: tr("trf_err_not_found_body"), retryTitle: tr("action_back")) {
                onIntent(.confirmDiscard)
            }
            .frame(maxHeight: .infinity)
            .contentTray()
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
        FormField(
            tr("trf_field_title"), placeholder: tr("trf_title_placeholder"),
            text: Binding(get: { state.draft.title }, set: { onIntent(.titleChanged($0)) }), maxLength: 100
        )
        TextAreaField(
            tr("trf_field_message"), placeholder: tr("trf_field_message_hint"),
            text: Binding(get: { state.draft.description }, set: { onIntent(.messageChanged($0)) }), maxLength: 2000,
            showsCounter: true
        )
        // 2026-12-23: name and notes first, the icon row third.
        IconQuickRow(items: state.iconRow, selected: state.draft.icon, color: state.draft.color, onSelect: { onIntent(.iconSelected($0)) }) {
            onIntent(.openSheet(.icon))
        }
        dates
        SelectField(
            tr("trf_field_currency"), value: currencyLabel, isLocked: state.currencyLocked
        ) { onIntent(.openSheet(.currency)) }
        if state.currencyLocked { HelpText(tr("trf_currency_locked")) }
        if state.isCreate {
            MembersBlock(state: state, onIntent: onIntent)
        }
        DetailsBlock(state: state, onIntent: onIntent)
    }

    /// Optional start / end (2026-11-29: out of "Thêm chi tiết", under "Lời nhắn"); each box opens "Chọn ngày đi", the
    /// end only once a start is set.
    @ViewBuilder private var dates: some View {
        HStack(alignment: .top, spacing: Spacing.md) {
            dateField(tr("trf_field_start_date"), state.draft.startDate, isEnabled: !state.datesLocked)
            VStack(alignment: .leading, spacing: Spacing.xs) {
                dateField(tr("trf_field_end_date"), state.draft.endDate, isEnabled: !state.datesLocked && state.draft.startDate != nil)
                if state.draft.startDate == nil { HelpText(tr("trf_end_date_need_start")) }
            }
        }
        if state.datesError { FieldError(tr("trf_error_end_before_start")) }
        HelpText(tr("trf_dates_hint"))
    }

    /// Date box (dd/mm/yyyy, "Chưa chọn" muted) opening the "Chọn ngày đi" sheet; dimmed while disabled (settling, or
    /// the end before a start is set).
    private func dateField(_ label: String, _ date: LocalDate?, isEnabled: Bool) -> some View {
        SelectField(
            label, value: date.map(DateText.full) ?? tr("trf_date_unset"), leadingIcon: Icon.calendar, isCompact: true,
            isPlaceholder: date == nil
        ) { onIntent(.openSheet(.dates)) }
        .disabled(!isEnabled)
        .opacity(isEnabled ? 1 : 0.38)
        .frame(maxWidth: .infinity)
    }

    /// SCR-004 "Chuyến đi còn n ngày" (shorter) / "Bỏ ngày của chuyến đi?" (dates removed); Huỷ keeps the form unsaved.
    private func shrinkDialog(_ shrink: PreviewDateChangeUseCase.Shrink?) -> TripDialog {
        let count = String(shrink?.movingPlaces ?? 0)
        let cleared = shrink?.dayCount == 0
        return TripDialog(
            icon: Icon.calendar,
            title: cleared ? tr("trf_clear_dates_title") : tr("trf_shrink_title", ["n": String(shrink?.dayCount ?? 0)]),
            message: cleared ? tr("trf_clear_dates_body", ["count": count])
                : tr("trf_shrink_body", ["count": count, "dropped": String(shrink?.droppedDays ?? 0)]),
            primary: .init(tr("action_save")) { onIntent(.confirmShrink) },
            cancel: .init(tr("action_cancel")) { onIntent(.cancelShrink) },
            art: "dialog-shrink"  // calendar losing its last day, the pin flies to Muốn đi (2026-12-24)
        )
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

#Preview("Edit · shrink dialog") {
    NavigationStack { TripFormScreen(state: TripFormPreviewData.shrink, onIntent: { _ in }) }
}

#Preview("Edit · clear dates dialog") {
    NavigationStack { TripFormScreen(state: TripFormPreviewData.clearDates, onIntent: { _ in }) }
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
