import CoreModel
import Foundation
import UserDomain

enum SettingsPreviewData {
    static let minh = User(id: UserID("user-minh"), displayName: "Minh", email: "minh@gmail.com", isGuest: false,
                           defaultCurrency: .vnd)
    static let huy = User(id: UserID("user-huy"), displayName: "Huy", email: nil, isGuest: true, defaultCurrency: .vnd)

    static let signedIn = SettingsUiState(user: minh, appVersion: "1.0.0", buildNumber: "1", supportEmail: "capybanana.dev@gmail.com")
    static let guest = SettingsUiState(user: huy, appVersion: "1.0.0", buildNumber: "1", supportEmail: "capybanana.dev@gmail.com")
    static let offline = SettingsUiState(user: minh, isOnline: false, appVersion: "1.0.0", buildNumber: "1",
                                         supportEmail: "capybanana.dev@gmail.com")
    static let exportReady = SettingsUiState(
        user: minh, export: DataExport(status: .ready, downloadURL: URL(string: "https://tripbunchapp.com/x.zip")),
        appVersion: "1.0.0", buildNumber: "1", supportEmail: "capybanana.dev@gmail.com"
    )
    static let exportFailed = SettingsUiState(user: minh, export: DataExport(status: .failed), appVersion: "1.0.0",
                                              buildNumber: "1", supportEmail: "capybanana.dev@gmail.com")
    static let loading = SettingsUiState()
    static let guestDelete: SettingsUiState = {
        var state = guest
        state.guestDeleteTyped = "XO"
        return state
    }()
}
