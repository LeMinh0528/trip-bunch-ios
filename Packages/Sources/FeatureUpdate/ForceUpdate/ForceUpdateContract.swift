import Foundation

struct ForceUpdateUiState: Equatable {
    var storeErrorVisible = false
}

enum ForceUpdateIntent {
    case updateTapped
    case storeOpenFailed
}

enum ForceUpdateUiEffect: Sendable {
    case openStore(URL)
}
