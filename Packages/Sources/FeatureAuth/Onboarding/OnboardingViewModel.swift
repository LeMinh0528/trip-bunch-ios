import CoreModel
import DesignSystem
import Foundation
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
                state.failure = (error as? AppError)?.code ?? .server
            }
        }
    }
}
