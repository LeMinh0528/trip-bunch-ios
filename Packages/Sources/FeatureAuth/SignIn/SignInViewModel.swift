import CoreModel
import Foundation
import Presentation
import UserDomain

@MainActor
final class SignInViewModel: ObservableObject {
    @Published private(set) var state: SignInUiState
    let effects = EffectQueue<SignInUiEffect>()
    private let signIn: SignInWithGoogleUseCase
    private let upgrade: UpgradeGuestUseCase
    private let connectivity: any Connectivity

    init(
        mode: SignInMode, hasInvite: Bool, signIn: SignInWithGoogleUseCase, upgrade: UpgradeGuestUseCase,
        connectivity: any Connectivity
    ) {
        state = SignInUiState(mode: mode, hasInvite: hasInvite && mode == .signIn)
        self.signIn = signIn
        self.upgrade = upgrade
        self.connectivity = connectivity
    }

    func observe() async {
        for await online in connectivity.observeIsOnline() { state.isOnline = online }
    }

    func send(_ intent: SignInIntent) {
        switch intent {
        case .googleTapped: authenticate()
        case .guestTapped: effects.send(.openGuest)
        }
    }

    private func authenticate() {
        guard state.canStart else { return }
        guard state.isOnline else { return effects.send(.offline) }
        state.isAuthenticating = true
        state.failure = nil
        let mode = state.mode
        Task {
            do {
                switch mode {
                case .signIn: _ = try await signIn()
                case .upgrade: _ = try await upgrade()
                }
                state.isAuthenticating = false
                effects.send(.finished)
            } catch is CancellationError {
                // User closed the Google dialog: back to the choice, no error, no request (FR-10).
                state.isAuthenticating = false
            } catch {
                // Upgrade 409 IDENTITY_IN_USE included: snackbar, the guest session is kept (FR-USER-14).
                state.isAuthenticating = false
                let action: SignInUiState.FailedAction = mode == .upgrade ? .upgrade : .signIn
                let failure = SignInUiState.Failure(action: action, code: (error as? AppError)?.code ?? .server)
                state.failure = failure
                effects.send(.failed(failure, retry: .googleTapped))
            }
        }
    }
}
