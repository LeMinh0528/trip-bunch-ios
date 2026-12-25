import AppComposition
import FeatureSettings
import SwiftUI

/// FeatureSettings wired into the App (root of the Settings tab, not an `AppRoute`).
extension AppNavigator {
    func settings(_ route: SettingsRoute) -> AnyView {
        AnyView(settingsView(route, dependencies: settingsDependencies, navigation: settingsNavigation))
    }

    private var settingsDependencies: SettingsDependencies {
        let c = container
        return SettingsDependencies(
            auth: c.auth, user: c.user, connectivity: c.connectivity, observeSyncState: c.observeSyncState,
            updateDisplayName: c.updateDisplayName, updateDefaultCurrency: c.updateDefaultCurrency, logout: c.logout,
            deleteAccount: c.deleteAccount, deleteGuestData: c.deleteGuestData, requestExport: c.requestDataExport,
            setTheme: c.setTheme,
            appInfo: AppInfo(
                version: c.appVersion, build: c.buildNumber, supportEmail: c.supportEmail, osVersion: c.osVersion,
                deviceModel: c.deviceModel, appStoreID: c.appStoreID
            )
        )
    }

    private var settingsNavigation: SettingsNavigation {
        SettingsNavigation(openUpgrade: { app.settingsRouter.present(.auth(.signIn(.upgrade))) })
    }
}
