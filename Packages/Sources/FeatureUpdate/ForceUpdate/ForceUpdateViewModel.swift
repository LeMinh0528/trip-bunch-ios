import Foundation
import Presentation

@MainActor
final class ForceUpdateViewModel: ObservableObject {
    @Published private(set) var state = ForceUpdateUiState()
    let effects = EffectQueue<ForceUpdateUiEffect>()
    private let appStoreURL: URL

    init(appStoreURL: URL) { self.appStoreURL = appStoreURL }

    func send(_ intent: ForceUpdateIntent) {
        switch intent {
        case .updateTapped: effects.send(.openStore(appStoreURL))
        case .storeOpenFailed: state.storeErrorVisible = true
        }
    }
}
