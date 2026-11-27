import CoreModel
import DesignSystem
import Foundation
import TripDomain

@MainActor
final class JoinLinkViewModel: ObservableObject {
    @Published private(set) var state = JoinLinkUiState()
    let effects = EffectQueue<JoinLinkUiEffect>()
    private let connectivity: any Connectivity
    private let inviteLinks: InviteLinkParser

    init(connectivity: any Connectivity, inviteLinks: InviteLinkParser) {
        self.connectivity = connectivity
        self.inviteLinks = inviteLinks
    }

    func observe() async {
        for await isOnline in connectivity.observeIsOnline() {
            state.isOnline = isOnline
            if isOnline { state.showsOfflineNote = false }
        }
    }

    func send(_ intent: JoinLinkIntent) {
        switch intent {
        case .inputChanged(let text): update(text, revealError: false)
        case .pasted(let text): update(text, revealError: true)
        case .focusLost: state.showsError = !state.input.isEmpty && state.token == nil
        case .clear: update("", revealError: false)
        case .continueTapped:
            guard let token = state.token else { return }
            guard state.isOnline else {
                state.showsOfflineNote = true
                return
            }
            effects.send(.openJoin(token))
        case .openScan: effects.send(.openScan)
        }
    }

    private func update(_ text: String, revealError: Bool) {
        state.input = text
        state.token = inviteLinks.token(in: text.trimmingCharacters(in: .whitespacesAndNewlines))
        state.showsError = revealError && !text.isEmpty && state.token == nil
        state.showsOfflineNote = false
    }
}
