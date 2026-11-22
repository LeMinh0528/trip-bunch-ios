struct JoinLinkUiState: Equatable {
    var input = ""
    var token: String?
    /// Format error shown only after a paste or when the field loses focus (SCR-031 §1.2).
    var showsError = false
    var showsOfflineNote = false
    var isOnline = true

    var canContinue: Bool { token != nil }
}

enum JoinLinkIntent: Sendable {
    case inputChanged(String)
    case pasted(String)
    case focusLost
    case clear
    case continueTapped
    case openScan
}

enum JoinLinkUiEffect: Sendable {
    case openJoin(String)
    case openScan
}
