import CoreModel
import UserDomain

struct SignInUiState: Equatable {
    /// Which action failed, for the title of the inline error box.
    enum FailedAction: Equatable { case signIn, upgrade, transfer }

    struct Failure: Equatable {
        let action: FailedAction
        let code: AppError.Code
    }

    let mode: SignInMode
    var isOnline = true
    var isAuthenticating = false
    var failure: Failure?
    /// 409 IDENTITY_IN_USE during upgrade: "Chuyển dữ liệu guest sang tài khoản đó?".
    var transferTarget: IdentityConflict?

    var canStart: Bool { isOnline && !isAuthenticating }
}

enum SignInIntent {
    case googleTapped
    case confirmTransfer
    case cancelTransfer
}

enum SignInUiEffect: Sendable {
    case finished
}
