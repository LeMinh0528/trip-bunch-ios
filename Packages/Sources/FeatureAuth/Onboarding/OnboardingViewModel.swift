import CoreModel
import Foundation
import Presentation
import UserDomain

@MainActor
final class OnboardingViewModel: ObservableObject {
    @Published private(set) var state: OnboardingUiState
    let effects = EffectQueue<OnboardingUiEffect>()
    private let startGuest: StartGuestSessionUseCase
    private let connectivity: any Connectivity

    init(hasInvite: Bool, startGuest: StartGuestSessionUseCase, connectivity: any Connectivity) {
        state = OnboardingUiState(hasInvite: hasInvite)
        self.startGuest = startGuest
        self.connectivity = connectivity
    }

    func observe() async {
        for await online in connectivity.observeIsOnline() { state.isOnline = online }
    }

    func send(_ intent: OnboardingIntent) {
        switch intent {
        case .pageChanged(let page): state.page = min(max(page, 0), OnboardingUiState.pageCount - 1)
        case .nextTapped: state.page = min(state.page + 1, OnboardingUiState.pageCount - 1)
        case .skipTapped: state.page = OnboardingUiState.pageCount - 1
        case .signInTapped: effects.send(.openSignIn)
        case .tryGuestTapped: state.step = .guestName
        case .backToWelcome:
            state.step = .welcome
            state.failure = nil
        case .nameChanged(let name):
            state.displayName = name
        case .continueTapped: submit()
        }
    }

    private func submit() {
        guard state.canContinue else { return }
        state.isSubmitting = true
        state.failure = nil
        let name = state.displayName
        Task {
            do {
                _ = try await startGuest(displayName: name)
                state.isSubmitting = false
                effects.send(.finished)
            } catch {
                // Keep the typed name; nothing is written locally on failure (SCR-001 FR-10).
                state.isSubmitting = false
                let code = (error as? AppError)?.code ?? .server
                state.failure = code
                effects.send(.failed(code))
            }
        }
    }
}
