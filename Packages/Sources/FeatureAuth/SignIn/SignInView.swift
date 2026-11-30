import CoreModel
import DesignSystem
import SwiftUI

/// SCR-002 entry.
struct SignInView: View {
    @StateObject private var viewModel: SignInViewModel
    private let navigation: AuthNavigation
    @State private var snackbar: SnackbarMessage?

    init(viewModel: @autoclosure @escaping () -> SignInViewModel, navigation: AuthNavigation) {
        _viewModel = StateObject(wrappedValue: viewModel())
        self.navigation = navigation
    }

    var body: some View {
        SignInScreen(state: viewModel.state, onIntent: viewModel.send, onClose: navigation.close, snackbar: $snackbar)
            .task { await viewModel.observe() }
            .task {
                for await effect in viewModel.effects.stream() {
                    switch effect {
                    case .finished: navigation.finished()
                    case .failed(let failure, let retry):
                        snackbar = SignInScreen.failureSnackbar(failure) { viewModel.send(retry) }
                    }
                }
            }
    }
}

struct SignInScreen: View {
    let state: SignInUiState
    let onIntent: (SignInIntent) -> Void
    var onClose: () -> Void = {}
    /// E3 failure, shown above the Google button.
    var snackbar: Binding<SnackbarMessage?> = .constant(nil)

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        GeometryReader { proxy in
            VStack(spacing: 0) {
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        hero(width: proxy.size.width, safeTop: proxy.safeAreaInsets.top)
                        VStack(alignment: .leading, spacing: Spacing.sm) {
                            Text(tr(state.mode == .upgrade ? "auth_title_upgrade" : "auth_title_sign_in")).onboardingTitle()
                            Text(tr(state.mode == .upgrade ? "auth_subtitle_upgrade" : "auth_subtitle_sign_in")).onboardingBody()
                            VStack(alignment: .leading, spacing: Spacing.md) {
                                Perk(icon: Icon.smartphone, text: tr("auth_perk_devices"))
                                Perk(icon: Icon.shieldCheck, text: tr("auth_perk_keep_data"))
                            }
                            .padding(.top, 6)
                        }
                        .padding(.horizontal, OnboardingMetrics.contentX)
                        .padding(.top, Spacing.lg)
                    }
                }
                .ignoresSafeArea(edges: .top)
                .snackbar(snackbar)
                OnboardingFooter(spacing: Spacing.md) {
                    if !state.isOnline { OfflineNote(tr("auth_error_offline")) }
                    GoogleButton(
                        tr(state.failure == nil ? "auth_google" : "auth_retry_google"), isLoading: state.isAuthenticating
                    ) { onIntent(.googleTapped) }
                    .disabled(!state.canStart)
                    Text(tr("auth_privacy_note"))
                        .typeStyle(.bodySmall)
                        .foregroundStyle(AppColor.onSurfaceVariant)
                        .multilineTextAlignment(.center)
                }
            }
        }
        .background(AppColor.onboardingBackground.ignoresSafeArea())
        .hidesNavigationBar()
        // wireframe SCR-002 "tài khoản đã có": title, the account row (avatar · name · "Google · email"), then the text.
        .tripDialog(
            isPresented: Binding(get: { state.transferTarget != nil }, set: { if !$0 { onIntent(.cancelTransfer) } })
        ) {
            TripDialog(
                kind: .brand, title: tr("auth_transfer_guest_title"), message: nil,
                primary: .init(tr("auth_transfer_guest_confirm")) { onIntent(.confirmTransfer) },
                cancel: .init(tr("action_cancel")) { onIntent(.cancelTransfer) }
            )
        } accessory: {
            if let target = state.transferTarget {
                VStack(alignment: .leading, spacing: Spacing.sm) {
                    HStack(spacing: Spacing.md) {
                        MemberAvatar(name: target.displayName, seed: target.displayName)
                        VStack(alignment: .leading, spacing: 0) {
                            Text(target.displayName).typeStyle(.bodyMedium).foregroundStyle(AppColor.onSurface)
                            if let email = target.email {
                                Text(tr("common_dot_join", ["a": "Google", "b": email])).typeStyle(.bodySmall)
                                    .foregroundStyle(AppColor.onSurfaceVariant).lineLimit(1)
                            }
                        }
                    }
                    .padding(.vertical, Spacing.xs)
                    Text(tr("auth_transfer_guest_body", ["account": target.displayName]))
                        .typeStyle(.bodyMedium).foregroundStyle(AppColor.onSurfaceVariant)
                }
            }
        }
    }

    /// Hero photo under the status bar and the clear top bar; wave bottom edge cut by code (tokens `assets.onboarding`).
    /// Leading button: back when pushed from onboarding, X when the upgrade is presented modally (keeps the guest).
    private func hero(width: CGFloat, safeTop: CGFloat) -> some View {
        let isUpgrade = state.mode == .upgrade
        return Image("OnboardingSignInHero", bundle: .module)
            .resizable()
            .scaledToFill()
            .frame(width: width, height: width / OnboardingMetrics.heroRatio, alignment: .top)
            .clipShape(WaveBottomShape())
            .accessibilityHidden(true)
            .overlay(alignment: .top) {
                ZStack {
                    OnboardingLogo(onPhoto: true)
                    HStack {
                        Button(action: isUpgrade ? onClose : { dismiss() }) {
                            Image(systemName: isUpgrade ? Icon.close : Icon.back)
                                .font(.system(size: ComponentSize.iconSmall, weight: .semibold))
                                .frame(width: ComponentSize.iconButton, height: ComponentSize.iconButton)
                                .contentShape(Circle())
                        }
                        .foregroundStyle(.white)
                        .accessibilityLabel(tr(isUpgrade ? "action_close" : "action_back"))
                        Spacer()
                    }
                }
                .padding(.horizontal, Spacing.xs)
                .frame(minHeight: 56)
                .padding(.top, safeTop)
            }
    }

    /// E3 error snackbar: what failed, why, "Thử lại".
    static func failureSnackbar(_ failure: SignInUiState.Failure, retry: @escaping @MainActor () -> Void) -> SnackbarMessage {
        SnackbarMessage(
            reason(failure.code), kind: .error, title: title(failure.action), actionTitle: tr("action_retry"), action: retry
        )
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

/// Read-only benefit line: tonal tile 36, radius 10 (secondaryContainer 70% over the background).
private struct Perk: View {
    let icon: String
    let text: String

    var body: some View {
        HStack(spacing: Spacing.md) {
            Image(systemName: icon)
                .font(.system(size: 18))
                .foregroundStyle(AppColor.onSecondaryContainer)
                .frame(width: 36, height: 36)
                .background {
                    RoundedRectangle(cornerRadius: 10, style: .continuous).fill(AppColor.onboardingBackground)
                        .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(AppColor.secondaryContainer.opacity(0.7)))
                }
            Text(text)
                .modifier(OnboardingText(face: .bodyLarge, size: 15, lineHeight: 20, relativeTo: .body))
                .foregroundStyle(AppColor.onOnboarding)
        }
    }
}

#Preview("Sign in") { SignInScreen(state: SignInPreviewData.signIn, onIntent: { _ in }) }
#Preview("Upgrade") { SignInScreen(state: SignInPreviewData.upgrade, onIntent: { _ in }) }
#Preview("Authenticating") { SignInScreen(state: SignInPreviewData.authenticating, onIntent: { _ in }) }
#Preview("Offline") { SignInScreen(state: SignInPreviewData.offline, onIntent: { _ in }) }
#Preview("Error") {
    SignInScreen(
        state: SignInPreviewData.error, onIntent: { _ in },
        snackbar: .constant(SignInScreen.failureSnackbar(SignInPreviewData.error.failure!) {})
    )
}
#Preview("Transfer dialog") { SignInScreen(state: SignInPreviewData.transfer, onIntent: { _ in }) }
