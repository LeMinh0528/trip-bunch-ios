import CoreModel
import CoreModelUI
import DesignSystem
import Foundation
import UIKit
import UserDomain

@MainActor
final class SettingsViewModel: ObservableObject {
    @Published private(set) var state: SettingsUiState
    let effects = EffectQueue<SettingsUiEffect>()
    private let deps: SettingsDependencies

    init(dependencies: SettingsDependencies) {
        deps = dependencies
        state = SettingsUiState(
            appVersion: dependencies.appVersion, buildNumber: dependencies.buildNumber,
            supportEmail: dependencies.supportEmail
        )
    }

    func observe() async {
        await withTaskGroup(of: Void.self) { group in
            group.addTask { await self.observeSession() }
            group.addTask { await self.observeConnectivity() }
            group.addTask { await self.observeTheme() }
            group.addTask { await self.observeExport() }
            group.addTask { await self.observeSyncState() }
        }
    }

    private func observeSession() async {
        for await user in deps.auth.observeSession() { state.user = user }
    }

    private func observeConnectivity() async {
        for await online in deps.connectivity.observeIsOnline() { state.isOnline = online }
    }

    private func observeTheme() async {
        for await theme in deps.user.observeTheme() { state.theme = theme }
    }

    private func observeExport() async {
        for await export in deps.user.observeExport() { state.export = export }
    }

    private func observeSyncState() async {
        for await sync in deps.observeSyncState() { state.pendingSyncCount = sync.totalUnsynced }
    }

    func send(_ intent: SettingsIntent) {
        switch intent {
        case .editNameTapped: state.nameEditor = .init(text: state.user?.displayName ?? "")
        case .nameChanged(let text): state.nameEditor?.text = text
        case .dismissNameEditor:
            if state.nameEditor?.isDirty == true { state.nameEditor?.isDiscardConfirmVisible = true } else { state.nameEditor = nil }
        case .confirmDiscardName: state.nameEditor = nil
        case .cancelDiscardName: state.nameEditor?.isDiscardConfirmVisible = false
        case .saveName: saveName()
        case .languageTapped: effects.send(.openAppSettings)
        case .currencyTapped: state.isCurrencyPickerShown = true
        case .currencyPicked(let code):
            state.isCurrencyPickerShown = false
            if let code, code != state.user?.defaultCurrency { saveCurrency(code) }
        case .themePicked(let theme):
            state.theme = theme
            let setTheme = deps.setTheme
            Task { await setTheme(theme) }
        case .exportTapped: requestExport()
        case .downloadTapped:
            // TODO(api): an expired signed URL is refreshed with getMyExport before opening (FR-17).
            if let url = state.export.downloadURL { effects.send(.openURL(url)) }
        case .logoutTapped: state.isLogoutChoiceShown = true
        case .dismissLogoutChoice: state.isLogoutChoiceShown = false
        case .logoutConfirmed:
            state.isLogoutChoiceShown = false
            logout()
        case .deleteAccountTapped: state.isDeleteConfirmShown = true
        case .dismissDeleteConfirm: state.isDeleteConfirmShown = false
        case .deleteAccountConfirmed:
            state.isDeleteConfirmShown = false
            state.isReauthFailedShown = false
            deleteAccount()
        case .dismissReauthFailed: state.isReauthFailedShown = false
        case .guestDeleteTapped: state.guestDeleteTyped = ""
        case .guestDeleteTyped(let text): state.guestDeleteTyped = text
        case .dismissGuestDelete: state.guestDeleteTyped = nil
        case .guestDeleteConfirmed: deleteGuest()
        case .upgradeTapped: effects.send(.openUpgrade)
        case .supportTapped: composeSupportMail()
        }
    }

    // MARK: Writes (online only, one at a time)

    private func run(_ busy: SettingsUiState.Busy, _ work: @escaping @MainActor () async throws -> Void,
                     onError: @escaping @MainActor (Error) -> Void) {
        guard state.busy == nil, state.isOnline else { return }
        state.busy = busy
        Task {
            do { try await work() } catch { onError(error) }
            state.busy = nil
        }
    }

    private func saveName() {
        guard let editor = state.nameEditor, editor.canSave else { return }
        let update = deps.updateDisplayName
        run(.saveName, { [weak self] in
            try await update(editor.text.trimmingCharacters(in: .whitespaces))
            self?.state.nameEditor = nil
            self?.effects.send(.info(tr("prf_saved")))
        }, onError: { [weak self] in self?.effects.send(.error(ErrorText.e3(tr("prf_err_save"), error: $0), retry: .saveName)) })
    }

    private func saveCurrency(_ code: CurrencyCode) {
        let update = deps.updateDefaultCurrency
        run(.currency, { try await update(code) }, onError: { [weak self] in
            self?.effects.send(.error(ErrorText.e3(tr("prf_err_save"), error: $0), retry: .currencyPicked(code)))
        })
    }

    private func requestExport() {
        let request = deps.requestExport
        run(.export, { try await request() }, onError: { [weak self] in
            self?.effects.send(.error(ErrorText.e3(tr("prf_err_export"), error: $0), retry: .exportTapped))
        })
    }

    /// SCR-024 (2026-11-23): logout only asks for confirmation and signs out this device.
    private func logout() {
        let useCase = deps.logout
        run(.logout, { try await useCase(allDevices: false) }, onError: { [weak self] in
            self?.effects.send(.error(ErrorText.e3(tr("prf_err_logout"), error: $0), retry: .logoutConfirmed))
        })
    }

    private func deleteAccount() {
        let delete = deps.deleteAccount
        run(.delete, { try await delete() }, onError: { [weak self] error in
            if error is CancellationError { return } // Google sheet cancelled: nothing deleted (AC-16).
            switch (error as? AppError)?.code {
            case .forbidden, .validation: self?.state.isReauthFailedShown = true
            default: self?.effects.send(.error(ErrorText.e3(tr("prf_err_delete"), error: error), retry: .deleteAccountConfirmed))
            }
        })
    }

    private func deleteGuest() {
        guard let typed = state.guestDeleteTyped else { return }
        let delete = deps.deleteGuestData
        run(.delete, { [weak self] in
            try await delete(typed: typed, confirmWord: tr("prf_delete_confirm_word"))
            self?.state.guestDeleteTyped = nil
        }, onError: { [weak self] in
            self?.effects.send(.error(ErrorText.e3(tr("prf_err_delete_guest"), error: $0), retry: .guestDeleteConfirmed))
        })
    }

    private func composeSupportMail() {
        let device = UIDevice.current
        let body = tr("prf_support_body", [
            "version": state.appVersion, "build": state.buildNumber,
            "os": "\(device.systemName) \(device.systemVersion)", "device": device.model,
            "userId": state.user?.id.rawValue ?? "",
        ])
        var components = URLComponents()
        components.scheme = "mailto"
        components.path = state.supportEmail
        components.queryItems = [URLQueryItem(name: "subject", value: tr("prf_support_subject")), URLQueryItem(name: "body", value: body)]
        guard let url = components.url else { return }
        effects.send(.composeSupportMail(url, fallbackAddress: state.supportEmail))
    }
}
