enum SignInPreviewData {
    static let signIn = SignInUiState(mode: .signIn)
    static let invite = SignInUiState(mode: .signIn, hasInvite: true)
    static let upgrade = SignInUiState(mode: .upgrade)
    static let authenticating = SignInUiState(mode: .signIn, isAuthenticating: true)
    static let offline = SignInUiState(mode: .signIn, isOnline: false)
    static let error = SignInUiState(mode: .signIn, failure: .init(action: .signIn, code: .forbidden))
}
