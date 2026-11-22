import CoreModel
import CoreModelUI
import DesignSystem
import Foundation
import TripDomain

@MainActor
final class JoinTripViewModel: ObservableObject {
    @Published private(set) var state = JoinTripUiState()
    let effects = EffectQueue<JoinTripUiEffect>()
    private let token: String
    private let deps: MembersDependencies

    init(token: String, dependencies: MembersDependencies) {
        self.token = token
        deps = dependencies
        if !JoinTokenFormat.isValid(token) { state.phase = .invalidLink }
    }

    func observe() async {
        for await isOnline in deps.connectivity.observeIsOnline() {
            state.isOnline = isOnline
            switch state.phase {
            case .loading, .loadError: await load()
            default: break
            }
        }
    }

    func send(_ intent: JoinTripIntent) {
        switch intent {
        case .retry, .refresh: Task { await load() }
        case .select(let member):
            state.selected = member
            state.newName = ""
            state.newNameError = nil
        case .newNameChanged(let text):
            state.newName = text
            state.selected = nil
            state.newNameError = TripRules.isNameTaken(text, in: state.preview?.memberNames ?? []) ? tr("join_error_name_taken") : nil
        case .submit: submit()
        case .cancelRequest: cancel()
        case .resend: resend()
        case .close: effects.send(.close)
        case .goHome: effects.send(.goHome)
        case .scanAnother: effects.send(.scan)
        case .dismissTakenDialog: state.takenName = nil
        }
    }

    private func load() async {
        guard state.phase != .invalidLink else { return }
        guard state.isOnline else {
            if state.preview == nil { state.phase = .loadError(offline: true) }
            return
        }
        do {
            let preview = try await deps.previewJoin(token: token)
            state.preview = preview
            if preview.alreadyMember || preview.myRequest?.status == .approved {
                effects.send(.openTrip(preview.tripId))
                return
            }
            switch preview.myRequest?.status {
            case .pending: if let request = preview.myRequest { state.phase = .pending(request) }
            case .rejected: if let request = preview.myRequest { state.phase = .rejected(request) }
            default: state.phase = .choose
            }
            if let selected = state.selected, !preview.unclaimedPlaceholders.contains(where: { $0.id == selected }) {
                state.selected = nil
            }
        } catch let error as AppError where error.code == .gone || error.code == .notFound {
            state.phase = .invalidLink
        } catch {
            if state.preview == nil { state.phase = .loadError(offline: ErrorText.isOffline(error)) }
        }
    }

    private func submit() {
        guard let preview = state.preview, state.canSend else { return }
        let selection = state.selected.map(SendJoinRequestUseCase.Selection.placeholder) ?? .newName(state.newName)
        state.isSubmitting = true
        Task {
            defer { state.isSubmitting = false }
            do {
                let request = try await deps.sendJoinRequest(preview, selection: selection)
                state.phase = .pending(request)
            } catch let error as AppError where error.code == .nameTaken || error.code == .validation {
                state.newNameError = tr("join_error_name_taken")
            } catch let error as AppError where error.code == .placeholderTaken {
                state.takenName = preview.unclaimedPlaceholders.first { $0.id == state.selected }?.displayName ?? ""
                state.selected = nil
                await load()
            } catch {
                effects.send(.snackbar(ErrorText.e3(tr("join_err_send"), error: error), retry: .submit))
            }
        }
    }

    private func cancel() {
        guard case .pending(let request) = state.phase, !state.isSubmitting else { return }
        guard state.isOnline else {
            effects.send(.snackbar(tr("join_cancel_need_network"), retry: nil))
            return
        }
        state.isSubmitting = true
        Task {
            defer { state.isSubmitting = false }
            do {
                try await deps.cancelJoinRequest(request.id)
                state.phase = .choose
            } catch {
                effects.send(.snackbar(ErrorText.e3(tr("join_err_cancel"), error: error), retry: .cancelRequest))
            }
        }
    }

    /// Back to "Bạn là ai trong nhóm?" with the previous choice pre-filled when still possible.
    private func resend() {
        guard case .rejected(let request) = state.phase else { return }
        let unclaimed = state.preview?.unclaimedPlaceholders ?? []
        if let claim = request.claimMemberId, unclaimed.contains(where: { $0.id == claim }) {
            state.selected = claim
        } else if let name = request.newDisplayName {
            state.newName = name
        }
        state.phase = .choose
    }
}
