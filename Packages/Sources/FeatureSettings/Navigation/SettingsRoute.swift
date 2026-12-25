import CoreModel
import SwiftUI
import Sync
import UserDomain

/// Public entry of FeatureSettings.
public enum SettingsRoute: Hashable, Sendable {
    /// SCR-024, root of the "Cài đặt" tab.
    case settings
}

/// Build and device facts shown in Settings and put in the support mail (platform values, injected by the App).
public struct AppInfo: Sendable, Equatable {
    public let version: String
    public let build: String
    public let supportEmail: String
    /// e.g. "iOS 18.2".
    public let osVersion: String
    /// e.g. "iPhone".
    public let deviceModel: String
    /// Numeric Apple ID: "Đánh giá" and the share text link to the App Store page.
    public let appStoreID: String

    public init(version: String, build: String, supportEmail: String, osVersion: String, deviceModel: String, appStoreID: String) {
        self.version = version
        self.build = build
        self.supportEmail = supportEmail
        self.osVersion = osVersion
        self.deviceModel = deviceModel
        self.appStoreID = appStoreID
    }
}

/// What the Settings screen reads and writes; built by the App from `AppContainer` (use cases are built there).
public struct SettingsDependencies {
    let auth: any AuthRepository
    let user: any UserRepository
    let connectivity: any Connectivity
    let observeSyncState: ObserveSyncStateUseCase
    let updateDisplayName: UpdateDisplayNameUseCase
    let updateDefaultCurrency: UpdateDefaultCurrencyUseCase
    let logout: LogoutUseCase
    let deleteAccount: DeleteAccountUseCase
    let deleteGuestData: DeleteGuestDataUseCase
    let requestExport: RequestDataExportUseCase
    let setTheme: SetThemeUseCase
    let appInfo: AppInfo

    public init(
        auth: any AuthRepository, user: any UserRepository, connectivity: any Connectivity,
        observeSyncState: ObserveSyncStateUseCase, updateDisplayName: UpdateDisplayNameUseCase,
        updateDefaultCurrency: UpdateDefaultCurrencyUseCase, logout: LogoutUseCase, deleteAccount: DeleteAccountUseCase,
        deleteGuestData: DeleteGuestDataUseCase, requestExport: RequestDataExportUseCase, setTheme: SetThemeUseCase,
        appInfo: AppInfo
    ) {
        self.auth = auth
        self.user = user
        self.connectivity = connectivity
        self.observeSyncState = observeSyncState
        self.updateDisplayName = updateDisplayName
        self.updateDefaultCurrency = updateDefaultCurrency
        self.logout = logout
        self.deleteAccount = deleteAccount
        self.deleteGuestData = deleteGuestData
        self.requestExport = requestExport
        self.setTheme = setTheme
        self.appInfo = appInfo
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
        SettingsView(
            viewModel: SettingsViewModel(
                auth: dependencies.auth, user: dependencies.user, connectivity: dependencies.connectivity,
                observeSyncState: dependencies.observeSyncState, updateDisplayName: dependencies.updateDisplayName,
                updateDefaultCurrency: dependencies.updateDefaultCurrency, logout: dependencies.logout,
                deleteAccount: dependencies.deleteAccount, deleteGuestData: dependencies.deleteGuestData,
                requestExport: dependencies.requestExport, setTheme: dependencies.setTheme, appInfo: dependencies.appInfo
            ),
            navigation: navigation
        )
    }
}
