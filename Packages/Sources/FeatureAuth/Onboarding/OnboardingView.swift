import CoreModel
import DesignSystem
import SwiftUI

/// SCR-001 entry.
struct OnboardingView: View {
    @StateObject private var viewModel: OnboardingViewModel
    private let navigation: AuthNavigation

    init(viewModel: @autoclosure @escaping () -> OnboardingViewModel, navigation: AuthNavigation) {
        _viewModel = StateObject(wrappedValue: viewModel())
        self.navigation = navigation
    }

    var body: some View {
        OnboardingScreen(state: viewModel.state, onIntent: viewModel.send)
            .hidesNavigationBar()
            .task { await viewModel.observe() }
            .task {
                for await effect in viewModel.effects.stream() {
                    switch effect {
                    case .openSignIn: navigation.openSignIn()
                    case .finished: navigation.finished()
                    }
                }
            }
    }
}

struct OnboardingScreen: View {
    let state: OnboardingUiState
    let onIntent: (OnboardingIntent) -> Void

    var body: some View {
        VStack(spacing: 0) {
            switch state.step {
            case .welcome: WelcomeStep(hasInvite: state.hasInvite, onIntent: onIntent)
            case .guestName: GuestNameStep(state: state, onIntent: onIntent)
            }
        }
        .background(AppColor.background)
    }
}

private struct WelcomeStep: View {
    let hasInvite: Bool
    let onIntent: (OnboardingIntent) -> Void

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(spacing: Spacing.xl) {
                    VStack(spacing: Spacing.md) {
                        AppLogo()
                        Text(tr("app_name")).typeStyle(.titleLarge).accessibilityAddTraits(.isHeader)
                        Text(tr("onb_tagline")).typeStyle(.body).foregroundStyle(AppColor.onSurfaceMuted)
                    }
                    .multilineTextAlignment(.center)
                    .padding(.top, 72)
                    if hasInvite { InviteCard() }
                }
                .padding(.horizontal, Spacing.lg)
            }
            StickyFooter {
                PrimaryButton(tr("onb_sign_in")) { onIntent(.signInTapped) }
                GhostButton(tr("onb_try_guest")) { onIntent(.tryGuestTapped) }
            }
        }
    }
}

/// "Bạn có một lời mời tham gia trip" — not tappable, no trip name (SCR-001 FR-09).
private struct InviteCard: View {
    var body: some View {
        Card {
            HStack(alignment: .top, spacing: Spacing.md) {
                IconTile(Icon.mailOpen)
                VStack(alignment: .leading, spacing: 2) {
                    Text(tr("onb_invite_title")).typeStyle(.bodyStrong)
                    Text(tr("onb_invite_body")).typeStyle(.caption).foregroundStyle(AppColor.onSurfaceMuted)
                }
            }
        }
        .accessibilityElement(children: .combine)
    }
}

private struct GuestNameStep: View {
    let state: OnboardingUiState
    let onIntent: (OnboardingIntent) -> Void

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                TopBarIconButton(Icon.back, accessibilityLabel: tr("action_back")) { onIntent(.backToWelcome) }
                Spacer()
            }
            .padding(.horizontal, Spacing.sm)
            ScrollView {
                VStack(alignment: .leading, spacing: Spacing.md) {
                    Text(tr("onb_guest_title")).typeStyle(.titleLarge).accessibilityAddTraits(.isHeader)
                    FormField(
                        tr("onb_display_name_label"), placeholder: tr("onb_display_name_placeholder"),
                        text: Binding(get: { state.displayName }, set: { onIntent(.nameChanged($0)) }), maxLength: 50
                    )
                    Banner(tr("onb_guest_note"))
                }
                .padding(.horizontal, Spacing.lg)
                .padding(.top, Spacing.md)
            }
            StickyFooter {
                if let failure = state.failure {
                    InlineErrorBox(title: tr("onb_err_guest_title"), message: Self.reason(failure))
                }
                PrimaryButton(
                    tr(state.failure == nil ? "action_continue" : "onb_retry"), isLoading: state.isSubmitting
                ) { onIntent(.continueTapped) }
                .disabled(!state.canContinue)
                if !state.isOnline { OfflineNote(tr("onb_error_offline")) }
            }
        }
    }

    static func reason(_ code: AppError.Code) -> String {
        switch code {
        case .network, .offline: tr("onb_err_guest_network")
        case .rateLimited: tr("onb_err_guest_rate_limited")
        default: tr("onb_err_guest_server")
        }
    }
}

#Preview("Welcome") { OnboardingScreen(state: OnboardingPreviewData.welcome, onIntent: { _ in }) }
#Preview("Welcome · invite") { OnboardingScreen(state: OnboardingPreviewData.welcomeInvite, onIntent: { _ in }) }
#Preview("Guest name") { OnboardingScreen(state: OnboardingPreviewData.guestName, onIntent: { _ in }) }
#Preview("Guest · offline") { OnboardingScreen(state: OnboardingPreviewData.guestOffline, onIntent: { _ in }) }
#Preview("Guest · error") { OnboardingScreen(state: OnboardingPreviewData.guestError, onIntent: { _ in }) }
