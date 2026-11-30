import CoreModel
import UserDomain

struct OnboardingUiState: Equatable {
    enum Step: Equatable { case welcome, guestName }

    var step: Step = .welcome
    /// Opened from a join link without a session: invite card (no trip name, the preview API needs a session).
    var hasInvite = false
    /// Welcome carousel page 0..<pageCount (SCR-001 FR-13); kept when coming back from the guest step / SCR-002.
    var page = 0
    static let pageCount = 3
    var displayName = ""
    var isOnline = true
    var isSubmitting = false
    /// Last guest-creation failure: the button reads "Thử lại" (the snackbar itself is the `.failed` effect).
    var failure: AppError.Code?

    var isNameValid: Bool { UserRules.validDisplayName(displayName) != nil }
    var canContinue: Bool { isNameValid && isOnline && !isSubmitting }
}

enum OnboardingIntent {
    case pageChanged(Int)
    case nextTapped
    case skipTapped
    case signInTapped
    case tryGuestTapped
    case backToWelcome
    case nameChanged(String)
    case continueTapped
}

enum OnboardingUiEffect: Sendable {
    case openSignIn
    case finished
    /// E3 snackbar above the button: guest session not created.
    case failed(AppError.Code)
}
