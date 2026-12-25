import CoreModel
import Foundation
import UserDomain

struct SettingsUiState: Equatable {
    /// nil until the profile is read from the device (loading).
    var user: User?
    var isOnline = true
    var theme: ThemePreference = .system
    var export: DataExport = .none
    var pendingSyncCount = 0
    var appVersion = ""
    var buildNumber = ""
    var supportEmail = ""
    var appStoreID = ""
    /// Operation in flight (disables the matching rows, no double submit).
    var busy: Busy?

    // Presentation state of sheets / dialogs owned by this screen.
    var nameEditor: NameEditor?
    var isCurrencyPickerShown = false
    var isLogoutChoiceShown = false
    var isDeleteConfirmShown = false
    var isReauthFailedShown = false
    var guestDeleteTyped: String?

    enum Busy: Equatable { case saveName, currency, logout, delete, export }

    /// "Sửa hồ sơ" (full screen) while non-nil.
    struct NameEditor: Equatable {
        var text: String
        var original: String
        var isDiscardConfirmVisible = false

        init(text: String) {
            self.text = text
            original = text
        }

        var isValid: Bool { UserRules.validDisplayName(text) != nil }
        var isDirty: Bool { text != original }
        var canSave: Bool { isValid && text.trimmingCharacters(in: .whitespaces) != original }
    }

    var isGuest: Bool { user?.isGuest ?? false }
    /// Apple's link for a manual "write a review" button (`requestReview` may show nothing).
    var reviewURL: URL? { URL(string: "\(StoreLinks.appStore(appStoreID))?action=write-review") }
    /// "Thường dùng" of the default-currency picker.
    /// ponytail: Settings has no trip list; trips' base currencies join "Thường dùng" when it gets one.
    var frequentCurrencies: [CurrencyCode] { CoreModel.frequentCurrencies(default: user?.defaultCurrency, tripCurrencies: []) }
}

enum SettingsIntent: Sendable {
    case editNameTapped
    case nameChanged(String)
    case saveName
    case dismissNameEditor
    case confirmDiscardName
    case cancelDiscardName
    case languageTapped
    case currencyTapped
    case currencyPicked(CurrencyCode?)
    case themePicked(ThemePreference)
    case exportTapped
    case downloadTapped
    case logoutTapped
    case logoutConfirmed
    case dismissLogoutChoice
    case deleteAccountTapped
    case deleteAccountConfirmed
    case dismissDeleteConfirm
    case dismissReauthFailed
    case guestDeleteTapped
    case guestDeleteTyped(String)
    case guestDeleteConfirmed
    case dismissGuestDelete
    case upgradeTapped
    case supportTapped
    case rateTapped
}

/// Store pages for "Đánh giá" and the share text (Android: same links in SettingsRoute.kt).
enum StoreLinks {
    static func appStore(_ id: String) -> String { "https://apps.apple.com/app/id\(id)" }
    static let googlePlay = "https://play.google.com/store/apps/details?id=com.capybanana.tripbunch"
}

enum SettingsUiEffect: Sendable {
    case openURL(URL)
    case openAppSettings
    case openUpgrade
    /// mailto: falls back to copying the address when no mail app is installed.
    case composeSupportMail(URL, fallbackAddress: String)
    /// E3 snackbar with "Thử lại" re-sending `retry`.
    case error(String, retry: SettingsIntent)
    case info(String)
}
