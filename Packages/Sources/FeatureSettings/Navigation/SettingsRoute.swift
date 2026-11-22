import CoreModel
import SwiftUI
import Sync
import UserDomain

/// Public entry of FeatureSettings.
public enum SettingsRoute: Hashable, Sendable {
    /// SCR-024, root of the "Cài đặt" tab.
    case settings
}

public struct SettingsDependencies {
    let auth: any AuthRepository
    let user: any UserRepository
    let updateDisplayName: UpdateDisplayNameUseCase
    let updateDefaultCurrency: UpdateDefaultCurrencyUseCase
    let logout: LogoutUseCase
    let deleteAccount: DeleteAccountUseCase
    let deleteGuestData: DeleteGuestDataUseCase
    let requestExport: RequestDataExportUseCase
    let setTheme: SetThemeUseCase
    let observeSyncState: ObserveSyncStateUseCase
    let connectivity: any Connectivity
    let appVersion: String
    let buildNumber: String
    let supportEmail: String

    public init(
        auth: any AuthRepository, user: any UserRepository, updateDisplayName: UpdateDisplayNameUseCase,
        updateDefaultCurrency: UpdateDefaultCurrencyUseCase, logout: LogoutUseCase, deleteAccount: DeleteAccountUseCase,
        deleteGuestData: DeleteGuestDataUseCase, requestExport: RequestDataExportUseCase, setTheme: SetThemeUseCase,
        observeSyncState: ObserveSyncStateUseCase, connectivity: any Connectivity, appVersion: String,
        buildNumber: String, supportEmail: String
    ) {
        self.auth = auth
        self.user = user
        self.updateDisplayName = updateDisplayName
        self.updateDefaultCurrency = updateDefaultCurrency
        self.logout = logout
        self.deleteAccount = deleteAccount
        self.deleteGuestData = deleteGuestData
        self.requestExport = requestExport
        self.setTheme = setTheme
        self.observeSyncState = observeSyncState
        self.connectivity = connectivity
        self.appVersion = appVersion
        self.buildNumber = buildNumber
        self.supportEmail = supportEmail
    }
}

public struct SettingsNavigation {
    /// Guest "Đăng nhập bằng Google" → SCR-002 in `upgrade` mode.
    /// Logout / delete end the session; the App reacts to `AuthRepository.observeSession()` and shows SCR-001.
    public var openUpgrade: () -> Void

    public init(openUpgrade: @escaping () -> Void) { self.openUpgrade = openUpgrade }
}

@MainActor @ViewBuilder
public func settingsView(_ route: SettingsRoute, dependencies: SettingsDependencies, navigation: SettingsNavigation) -> some View {
    switch route {
    case .settings:
        SettingsView(viewModel: SettingsViewModel(dependencies: dependencies), navigation: navigation)
    }
}
