import CoreModel
import UserDomain

struct SignInUiState: Equatable {
    /// Which action failed, for the title of the error snackbar.
    enum FailedAction: Equatable { case signIn, upgrade, transfer }

    struct Failure: Equatable {
        let action: FailedAction
        let code: AppError.Code
    }

    let mode: SignInMode
    var isOnline = true
    var isAuthenticating = false
    /// Last failure: the button reads "Thử lại với Google" (the snackbar itself is the `.failed` effect).
    var failure: Failure?
    /// 409 IDENTITY_IN_USE during upgrade: "Chuyển dữ liệu guest sang tài khoản đó?".
    var transferTarget: IdentityConflict?

    var canStart: Bool { isOnline && !isAuthenticating }
}

enum SignInIntent: Sendable {
    case googleTapped
    case confirmTransfer
    case cancelTransfer
}

enum SignInUiEffect: Sendable {
    case finished
    /// E3 snackbar above the Google button, "Thử lại" = `retry`.
    case failed(SignInUiState.Failure, retry: SignInIntent)
}
