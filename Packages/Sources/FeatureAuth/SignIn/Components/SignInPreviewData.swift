import UserDomain

enum SignInPreviewData {
    static let signIn = SignInUiState(mode: .signIn)
    static let upgrade = SignInUiState(mode: .upgrade)
    static let authenticating = SignInUiState(mode: .signIn, isAuthenticating: true)
    static let offline = SignInUiState(mode: .signIn, isOnline: false)
    static let error = SignInUiState(mode: .signIn, failure: .init(action: .signIn, code: .forbidden))
    static let transfer = SignInUiState(
        mode: .upgrade, transferTarget: IdentityConflict(displayName: "Minh", email: "minh@gmail.com")
    )
}
