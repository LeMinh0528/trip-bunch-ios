import CoreModel
import CoreModelUI
import DesignSystem
import SwiftUI
import UserDomain

/// All sheets and dialogs of SCR-024, driven by `SettingsUiState` (the screen owns their open state).
struct SettingsDialogs: ViewModifier {
    let state: SettingsUiState
    let onIntent: (SettingsIntent) -> Void

    func body(content: Content) -> some View {
        content
            .sheet(isPresented: binding(state.nameEditor != nil, .dismissNameEditor)) {
                NameEditorSheet(state: state, onIntent: onIntent).shortSheet()
            }
            .sheet(isPresented: binding(state.isCurrencyPickerShown, .currencyPicked(nil))) {
                CurrencyPickerSheet(
                    title: tr("prf_default_currency"), selected: state.user?.defaultCurrency ?? .vnd,
                    onSelect: { onIntent(.currencyPicked($0)) }, onClose: { onIntent(.currencyPicked(nil)) }
                )
                .fullHeightSheet()
            }
            .sheet(isPresented: binding(state.guestDeleteTyped != nil, .dismissGuestDelete)) {
                GuestDeleteSheet(state: state, onIntent: onIntent).shortSheet()
            }
            .confirmationDialog(tr("prf_logout"), isPresented: binding(state.isLogoutChoiceShown, .dismissLogoutChoice),
                                titleVisibility: .visible) {
                Button(tr("prf_logout_this_device"), role: .destructive) { onIntent(.logoutConfirmed(allDevices: false)) }
                Button(tr("prf_logout_all_devices"), role: .destructive) { onIntent(.logoutConfirmed(allDevices: true)) }
                Button(tr("action_cancel"), role: .cancel) { onIntent(.dismissLogoutChoice) }
            } message: {
                if state.pendingSyncCount > 0 {
                    Text(tr("prf_logout_pending_warning", ["n": String(state.pendingSyncCount)]))
                }
            }
            .alert(tr("prf_delete_account"), isPresented: binding(state.isDeleteConfirmShown, .dismissDeleteConfirm)) {
                Button(tr("action_delete"), role: .destructive) { onIntent(.deleteAccountConfirmed) }
                Button(tr("action_cancel"), role: .cancel) { onIntent(.dismissDeleteConfirm) }
            } message: {
                Text(tr("prf_delete_reauth"))
            }
            .alert(tr("prf_err_reauth_title"), isPresented: binding(state.isReauthFailedShown, .dismissReauthFailed)) {
                Button(tr("err_session_expired_cta")) { onIntent(.deleteAccountConfirmed) }
                Button(tr("action_close"), role: .cancel) { onIntent(.dismissReauthFailed) }
            } message: {
                Text(tr("prf_err_reauth_body"))
            }
    }

    private func binding(_ isOn: Bool, _ onDismiss: SettingsIntent) -> Binding<Bool> {
        Binding(get: { isOn }, set: { if !$0 { onIntent(onDismiss) } })
    }
}

private struct NameEditorSheet: View {
    let state: SettingsUiState
    let onIntent: (SettingsIntent) -> Void

    var body: some View {
        let text = state.nameEditor?.text ?? ""
        let isValid = state.nameEditor?.isValid ?? false
        VStack(alignment: .leading, spacing: Spacing.md) {
            FormField(
                tr("prf_display_name"), text: Binding(get: { text }, set: { onIntent(.nameChanged($0)) }),
                error: isValid ? nil : tr("prf_name_error"), maxLength: 50
            )
            if !state.isOnline { OfflineNote(tr("prf_error_offline")) }
            PrimaryButton(tr("action_save"), isLoading: state.busy == .saveName) { onIntent(.saveName) }
                .disabled(!isValid || !state.isOnline)
        }
        .padding(Spacing.lg)
    }
}

/// Guest data deletion: type the confirm word ("XOÁ") to enable the destructive button (AC-15).
private struct GuestDeleteSheet: View {
    let state: SettingsUiState
    let onIntent: (SettingsIntent) -> Void

    var body: some View {
        let typed = state.guestDeleteTyped ?? ""
        let matches = typed.trimmingCharacters(in: .whitespaces) == tr("prf_delete_confirm_word")
        VStack(alignment: .leading, spacing: Spacing.md) {
            Text(tr("prf_delete_guest_data")).typeStyle(.title)
            FormField(tr("prf_delete_type_confirm"), text: Binding(get: { typed }, set: { onIntent(.guestDeleteTyped($0)) }))
            if !state.isOnline { OfflineNote(tr("prf_delete_guest_need_network")) }
            Button(role: .destructive) { onIntent(.guestDeleteConfirmed) } label: {
                Text(tr("prf_delete_guest_data")).typeStyle(.bodyStrong).frame(maxWidth: .infinity, minHeight: TouchTarget.minimum)
            }
            .buttonStyle(.borderedProminent)
            .tint(AppColor.negative)
            .disabled(!matches || !state.isOnline || state.busy != nil)
        }
        .padding(Spacing.lg)
    }
}
