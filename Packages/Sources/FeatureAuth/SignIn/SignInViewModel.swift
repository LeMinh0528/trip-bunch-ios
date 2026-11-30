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
    /// id_token of the failed upgrade, resent when the user confirms the transfer (SCR-002 FR-05).
    private var pendingToken: String?

    init(
        mode: SignInMode, signIn: SignInWithGoogleUseCase, upgrade: UpgradeGuestUseCase,
        connectivity: any Connectivity
    ) {
        state = SignInUiState(mode: mode)
        self.signIn = signIn
        self.upgrade = upgrade
        self.connectivity = connectivity
    }

    func observe() async {
        for await online in connectivity.observeIsOnline() { state.isOnline = online }
    }

    func send(_ intent: SignInIntent) {
        switch intent {
        case .googleTapped: authenticate(transfer: false)
        case .confirmTransfer:
            state.transferTarget = nil
            authenticate(transfer: true)
        case .cancelTransfer:
            // Keeps the guest session untouched (FR-USER-14).
            state.transferTarget = nil
        }
    }

    private func authenticate(transfer: Bool) {
        guard state.canStart else { return }
        state.isAuthenticating = true
        state.failure = nil
        let mode = state.mode
        Task {
            do {
                switch mode {
                case .signIn: _ = try await signIn()
                case .upgrade:
                    _ = try await upgrade(existingToken: transfer ? pendingToken : nil, transferGuestData: transfer)
                }
                state.isAuthenticating = false
                effects.send(.finished)
            } catch is CancellationError {
                // User closed the Google dialog: back to the choice, no error, no request (FR-10).
                state.isAuthenticating = false
            } catch let error as AppError where error.code == .identityInUse && !transfer {
                state.isAuthenticating = false
                pendingToken = error.details[UpgradeGuestUseCase.tokenKey]
                state.transferTarget = IdentityConflict(
                    displayName: error.details["display_name"] ?? "", email: error.details["email"]
                )
            } catch {
                state.isAuthenticating = false
                let action: SignInUiState.FailedAction = transfer ? .transfer : (mode == .upgrade ? .upgrade : .signIn)
                let failure = SignInUiState.Failure(action: action, code: (error as? AppError)?.code ?? .server)
                state.failure = failure
                effects.send(.failed(failure, retry: transfer ? .confirmTransfer : .googleTapped))
            }
        }
    }
}
