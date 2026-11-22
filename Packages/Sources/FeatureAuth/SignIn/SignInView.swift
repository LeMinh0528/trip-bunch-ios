import CoreModel
import DesignSystem
import SwiftUI

/// SCR-002 entry.
struct SignInView: View {
    @StateObject private var viewModel: SignInViewModel
    private let navigation: AuthNavigation

    init(viewModel: @autoclosure @escaping () -> SignInViewModel, navigation: AuthNavigation) {
        _viewModel = StateObject(wrappedValue: viewModel())
        self.navigation = navigation
    }

    var body: some View {
        SignInScreen(state: viewModel.state, onIntent: viewModel.send, onClose: navigation.close)
            .task { await viewModel.observe() }
            .task {
                for await effect in viewModel.effects.stream() {
                    switch effect {
                    case .finished: navigation.finished()
                    }
                }
            }
    }
}

struct SignInScreen: View {
    let state: SignInUiState
    let onIntent: (SignInIntent) -> Void
    var onClose: () -> Void = {}

    var body: some View {
        VStack(spacing: 0) {
            Spacer()
            VStack(spacing: Spacing.md) {
                AppLogo()
                Text(tr(state.mode == .upgrade ? "auth_title_upgrade" : "auth_title_sign_in"))
                    .typeStyle(.titleLarge)
                    .accessibilityAddTraits(.isHeader)
            }
            Spacer()
            StickyFooter {
                if let failure = state.failure {
                    InlineErrorBox(title: Self.title(failure.action), message: Self.reason(failure.code))
                }
                GoogleButton(
                    tr(state.failure == nil ? "auth_google" : "auth_retry_google"), isLoading: state.isAuthenticating
                ) { onIntent(.googleTapped) }
                .disabled(!state.canStart)
                if !state.isOnline { OfflineNote(tr("auth_error_offline")) }
                Text(tr("auth_privacy_note"))
                    .typeStyle(.caption)
                    .foregroundStyle(AppColor.onSurfaceMuted)
                    .multilineTextAlignment(.center)
            }
        }
        .background(AppColor.background)
        .modifier(UpgradeCloseButton(isUpgrade: state.mode == .upgrade, onClose: onClose))
        .alert(
            tr("auth_transfer_guest_title"),
            isPresented: Binding(get: { state.transferTarget != nil }, set: { if !$0 { onIntent(.cancelTransfer) } }),
            presenting: state.transferTarget
        ) { _ in
            Button(tr("auth_transfer_guest_confirm")) { onIntent(.confirmTransfer) }
            Button(tr("action_cancel"), role: .cancel) { onIntent(.cancelTransfer) }
        } message: { target in
            let account = target.email.map { tr("common_dot_join", ["a": target.displayName, "b": $0]) } ?? target.displayName
            Text(tr("auth_transfer_guest_body", ["account": account]))
        }
    }

    static func title(_ action: SignInUiState.FailedAction) -> String {
        switch action {
        case .signIn: tr("auth_error_generic")
        case .upgrade: tr("auth_err_upgrade_title")
        case .transfer: tr("auth_err_transfer_title")
        }
    }

    static func reason(_ code: AppError.Code) -> String {
        switch code {
        case .forbidden, .validation: tr("auth_err_google")
        case .network, .offline: tr("auth_err_network")
        case .rateLimited: tr("auth_err_rate_limited")
        default: tr("auth_err_server")
        }
    }
}

/// Upgrade is presented modally (from the guest banner / Settings): X closes it and keeps the guest session.
private struct UpgradeCloseButton: ViewModifier {
    let isUpgrade: Bool
    let onClose: () -> Void

    func body(content: Content) -> some View {
        if isUpgrade { content.closeButton(action: onClose) } else { content }
    }
}

#Preview("Sign in") { SignInScreen(state: SignInPreviewData.signIn, onIntent: { _ in }) }
#Preview("Upgrade") { SignInScreen(state: SignInPreviewData.upgrade, onIntent: { _ in }) }
#Preview("Authenticating") { SignInScreen(state: SignInPreviewData.authenticating, onIntent: { _ in }) }
#Preview("Offline") { SignInScreen(state: SignInPreviewData.offline, onIntent: { _ in }) }
#Preview("Error") { SignInScreen(state: SignInPreviewData.error, onIntent: { _ in }) }
#Preview("Transfer dialog") { SignInScreen(state: SignInPreviewData.transfer, onIntent: { _ in }) }
