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
            .fullScreenCover(isPresented: Binding(get: { state.nameEditor != nil }, set: { _ in })) {
                EditProfileScreen(state: state, onIntent: onIntent)
            }
            .sheet(isPresented: binding(state.isCurrencyPickerShown, .currencyPicked(nil))) {
                CurrencyPickerSheet(
                    title: tr("prf_default_currency"), selected: state.user?.defaultCurrency ?? .vnd,
                    // ponytail: Settings has no trip list; trips' base currencies join "Thường dùng" when it gets one.
                    frequent: CurrencyPickerSheet.frequent(defaultCurrency: state.user?.defaultCurrency, tripCurrencies: []),
                    onSelect: { onIntent(.currencyPicked($0)) }, onClose: { onIntent(.currencyPicked(nil)) }
                )
                .fullHeightSheet()
            }
            .sheet(isPresented: binding(state.guestDeleteTyped != nil, .dismissGuestDelete)) {
                GuestDeleteSheet(state: state, onIntent: onIntent).shortSheet()
            }
            .tripDialog(isPresented: binding(state.isLogoutChoiceShown, .dismissLogoutChoice)) {
                TripDialog(
                    kind: .brand, icon: Icon.logout, title: tr("prf_logout_dialog_title"), message: logoutMessage,
                    primary: .init(tr("prf_logout"), isDestructive: true) { onIntent(.logoutConfirmed) },
                    cancel: .init(tr("action_cancel")) { onIntent(.dismissLogoutChoice) }
                )
            }
            .tripDialog(isPresented: binding(state.isDeleteConfirmShown, .dismissDeleteConfirm)) {
                TripDialog(
                    kind: .danger, icon: Icon.delete, title: tr("prf_delete_account"), message: tr("prf_delete_reauth"),
                    primary: .init(tr("action_delete"), isDestructive: true) { onIntent(.deleteAccountConfirmed) },
                    cancel: .init(tr("action_cancel")) { onIntent(.dismissDeleteConfirm) }
                )
            }
            .tripDialog(isPresented: binding(state.isReauthFailedShown, .dismissReauthFailed)) {
                TripDialog(
                    kind: .warning, icon: Icon.warning, title: tr("prf_err_reauth_title"), message: tr("prf_err_reauth_body"),
                    primary: .init(tr("err_session_expired_cta")) { onIntent(.deleteAccountConfirmed) },
                    cancel: .init(tr("action_close")) { onIntent(.dismissReauthFailed) }
                )
            }
    }

    private var logoutMessage: String {
        let body = tr("prf_logout_dialog_body")
        guard state.pendingSyncCount > 0 else { return body }
        return body + "\n" + tr("prf_logout_pending_warning", ["n": String(state.pendingSyncCount)])
    }

    private func binding(_ isOn: Bool, _ onDismiss: SettingsIntent) -> Binding<Bool> {
        Binding(get: { isOn }, set: { if !$0 { onIntent(onDismiss) } })
    }
}

/// "Sửa hồ sơ" (SCR-024 §1.1): × + title, large letter avatar following the typed name, "Tên hiển thị" 1–50 with
/// counter, read-only "Tài khoản" block (guest: Google sign-in button instead), "Lưu" needs network.
private struct EditProfileScreen: View {
    let state: SettingsUiState
    let onIntent: (SettingsIntent) -> Void

    var body: some View {
        let editor = state.nameEditor ?? .init(text: "")
        NavigationStack {
            VStack(spacing: 0) {
                ScreenBody {
                    VStack(spacing: Spacing.sm) {
                        MemberAvatar(name: editor.text, seed: state.user?.id.rawValue ?? "", size: .hero)
                        Text(tr("prf_avatar_hint")).typeStyle(.bodySmall).foregroundStyle(AppColor.onSurfaceVariant)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, Spacing.md)
                    FormField(
                        tr("prf_display_name"), text: Binding(get: { editor.text }, set: { onIntent(.nameChanged($0)) }),
                        error: editor.text.trimmingCharacters(in: .whitespaces).isEmpty ? tr("prf_error_name_empty") : nil,
                        help: tr("prf_display_name_hint"), maxLength: 50
                    )
                    if let user = state.user {
                        if user.isGuest {
                            GoogleButton(tr("prf_guest_sign_in_google")) { onIntent(.upgradeTapped) }
                                .padding(.top, Spacing.sm)
                        } else {
                            SectionHeader(tr("prf_account_block"))
                            GroupedSection {
                                HStack(spacing: Spacing.lg) {
                                    ListRow(title: tr("prf_guest_sign_in_google"), subtitle: user.email, leadingIcon: Icon.mail)
                                    Image(systemName: Icon.lock)
                                        .foregroundStyle(AppColor.onSurfaceVariant)
                                        .accessibilityLabel(tr("prf_account_locked_a11y"))
                                }
                            }
                        }
                    }
                }
                StickyFooter {
                    if !state.isOnline { OfflineNote(tr("prf_error_offline")) }
                    PrimaryButton(tr("action_save"), isLoading: state.busy == .saveName) { onIntent(.saveName) }
                        .disabled(!editor.canSave || !state.isOnline)
                }
            }
            .topBar(tr("prf_edit_title"))
            .closeButton { onIntent(.dismissNameEditor) }
            .tripDialog(isPresented: Binding(get: { editor.isDiscardConfirmVisible }, set: { _ in })) {
                .discardChanges(
                    title: tr("form_discard_title_edit"),
                    onKeep: { onIntent(.cancelDiscardName) }, onDiscard: { onIntent(.confirmDiscardName) }
                )
            }
        }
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
            SheetTitle(tr("prf_delete_guest_data"))
            FormField(tr("prf_delete_type_confirm"), text: Binding(get: { typed }, set: { onIntent(.guestDeleteTyped($0)) }))
            if !state.isOnline { OfflineNote(tr("prf_delete_guest_need_network")) }
            PrimaryButton(tr("prf_delete_guest_data"), isLoading: state.busy == .delete, isDestructive: true) {
                onIntent(.guestDeleteConfirmed)
            }
            .disabled(!matches || !state.isOnline || state.busy != nil)
        }
        .padding(Spacing.lg)
    }
}
