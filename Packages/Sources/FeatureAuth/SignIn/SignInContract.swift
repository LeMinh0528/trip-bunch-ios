import CoreModel

struct SignInUiState: Equatable {
    /// Which action failed, for the title of the error snackbar.
    enum FailedAction: Equatable { case signIn, upgrade }

    struct Failure: Equatable {
        let action: FailedAction
        let code: AppError.Code
    }

    let mode: SignInMode
    /// Opened from a join link without a session (`signIn` mode): invite card above the title.
    var hasInvite = false
    var isOnline = true
    var isAuthenticating = false
    /// Last failure: the button reads "Thử lại với Google" (the snackbar itself is the `.failed` effect).
    var failure: Failure?

    var canStart: Bool { isOnline && !isAuthenticating }
}

enum SignInIntent: Sendable {
    case googleTapped
    case guestTapped
}

enum SignInUiEffect: Sendable {
    case openGuest
    case finished
    /// E3 snackbar above the Google button, "Thử lại" = `retry`.
    case failed(SignInUiState.Failure, retry: SignInIntent)
}
