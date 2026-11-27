import CoreModel

enum OnboardingPreviewData {
    static let welcome = OnboardingUiState()
    static let welcomeSplit = OnboardingUiState(page: 1)
    static let welcomeLast = OnboardingUiState(page: 2)
    static let welcomeInvite = OnboardingUiState(hasInvite: true)
    static let guestName = OnboardingUiState(step: .guestName, displayName: "Huy")
    static let guestOffline = OnboardingUiState(step: .guestName, displayName: "Huy", isOnline: false)
    static let guestError = OnboardingUiState(step: .guestName, displayName: "Minh", failure: .network)
}
