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
                    case .openGuest: navigation.openGuest()
                    case .finished: navigation.finished()
                    case .offline: snackbar = SnackbarMessage(tr("auth_error_offline"), icon: Icon.offline)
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

    var body: some View {
        GeometryReader { proxy in
            VStack(spacing: 0) {
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        hero(width: proxy.size.width, safeTop: proxy.safeAreaInsets.top)
                        VStack(alignment: .leading, spacing: Spacing.sm) {
                            if state.hasInvite { InviteCard().padding(.bottom, Spacing.sm) }
                            Text(title).onboardingTitle()
                            Text(subtitle).onboardingBody()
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
                    // The label stays after an error: "Thử lại" lives in the E3 snackbar.
                    GoogleButton(tr("auth_google"), isLoading: state.isAuthenticating) { onIntent(.googleTapped) }
                    .disabled(!state.canStart)
                    if state.mode == .signIn {
                        OnboardingTextButton(title: tr("onb_try_guest"), color: AppColor.primary) { onIntent(.guestTapped) }
                            .disabled(state.isAuthenticating)
                    }
                    Text(tr("auth_privacy_note"))
                        .typeStyle(.bodySmall)
                        .foregroundStyle(AppColor.onSurfaceVariant)
                        .multilineTextAlignment(.center)
                }
            }
        }
        .background(AppColor.onboardingBackground.ignoresSafeArea())
        .hidesNavigationBar()
    }

    private var title: String {
        switch state.mode {
        case .signIn: tr("auth_title_sign_in")
        case .upgrade: tr("auth_title_upgrade")
        }
    }

    private var subtitle: String {
        switch state.mode {
        case .signIn: tr("auth_subtitle_sign_in")
        case .upgrade: tr("auth_subtitle_upgrade")
        }
    }

    /// Hero photo under the status bar and the clear top bar; wave bottom edge cut by code (tokens `assets.onboarding`).
    /// White Back on the left only in upgrade mode (keeps the guest); sign-in is a root (Back leaves the app).
    private func hero(width: CGFloat, safeTop: CGFloat) -> some View {
        Image("OnboardingSignInHero", bundle: .module)
            .resizable()
            .scaledToFill()
            .frame(width: width, height: width / OnboardingMetrics.heroRatio, alignment: .top)
            .clipShape(WaveBottomShape())
            .accessibilityHidden(true)
            .overlay(alignment: .top) {
                ZStack {
                    OnboardingLogo(onPhoto: true)
                    if state.mode == .upgrade {
                        HStack {
                            Button(action: onClose) {
                                Image(systemName: Icon.back)
                                    .font(.system(size: ComponentSize.iconSmall, weight: .semibold))
                                    .frame(width: ComponentSize.iconButton, height: ComponentSize.iconButton)
                                    .contentShape(Circle())
                            }
                            .foregroundStyle(.white)
                            .topBarButtonDisc()
                            .accessibilityLabel(tr("action_back"))
                            Spacer()
                        }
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
        }
    }

    static func reason(_ code: AppError.Code) -> String {
        switch code {
        case .forbidden, .validation: tr("auth_err_google")
        case .network, .offline: tr("auth_err_network")
        case .rateLimited: tr("auth_err_rate_limited")
        case .identityInUse: tr("auth_err_identity_in_use")
        default: tr("auth_err_server")
        }
    }
}

/// "Bạn có một lời mời tham gia chuyến đi" — not tappable, no trip name (SCR-001 FR-09); onboarding card, card shadow.
private struct InviteCard: View {
    var body: some View {
        HStack(alignment: .top, spacing: Spacing.md) {
            Image(systemName: Icon.mailOpen)
                .font(.system(size: 18))
                .foregroundStyle(AppColor.onTertiaryContainer)
                .frame(width: 40, height: 40)
                .background(AppColor.tertiaryContainer, in: Circle())
            VStack(alignment: .leading, spacing: 2) {
                Text(tr("onb_invite_title"))
                    .modifier(OnboardingText(face: .titleMedium, size: 15, lineHeight: 20, relativeTo: .subheadline))
                    .foregroundStyle(AppColor.onOnboarding)
                Text(tr("onb_invite_body")).typeStyle(.bodySmall).foregroundStyle(AppColor.onSurfaceVariant)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(AppColor.onboardingCard, in: RoundedRectangle(cornerRadius: Radius.lg, style: .continuous))
        .elevation(.card, cornerRadius: Radius.lg)
        .accessibilityElement(children: .combine)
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
#Preview("Invite") { SignInScreen(state: SignInPreviewData.invite, onIntent: { _ in }) }
#Preview("Upgrade") { SignInScreen(state: SignInPreviewData.upgrade, onIntent: { _ in }) }
#Preview("Authenticating") { SignInScreen(state: SignInPreviewData.authenticating, onIntent: { _ in }) }
#Preview("Offline") { SignInScreen(state: SignInPreviewData.offline, onIntent: { _ in }) }
#Preview("Error") {
    SignInScreen(
        state: SignInPreviewData.error, onIntent: { _ in },
        snackbar: .constant(SignInScreen.failureSnackbar(SignInPreviewData.error.failure!) {})
    )
}
