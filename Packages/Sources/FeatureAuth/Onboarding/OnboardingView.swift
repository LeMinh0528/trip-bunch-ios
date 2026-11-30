import CoreModel
import DesignSystem
import SwiftUI

/// SCR-001 entry.
struct OnboardingView: View {
    @StateObject private var viewModel: OnboardingViewModel
    private let navigation: AuthNavigation
    @State private var snackbar: SnackbarMessage?

    init(viewModel: @autoclosure @escaping () -> OnboardingViewModel, navigation: AuthNavigation) {
        _viewModel = StateObject(wrappedValue: viewModel())
        self.navigation = navigation
    }

    var body: some View {
        OnboardingScreen(state: viewModel.state, onIntent: viewModel.send, snackbar: $snackbar)
            .hidesNavigationBar()
            .task { await viewModel.observe() }
            .task {
                for await effect in viewModel.effects.stream() {
                    switch effect {
                    case .openSignIn: navigation.openSignIn()
                    case .finished: navigation.finished()
                    case .failed(let code):
                        snackbar = GuestNameStep.failureSnackbar(code) { viewModel.send(.continueTapped) }
                    }
                }
            }
    }
}

struct OnboardingScreen: View {
    let state: OnboardingUiState
    let onIntent: (OnboardingIntent) -> Void
    /// Guest step E3 failure, shown above its button.
    var snackbar: Binding<SnackbarMessage?> = .constant(nil)

    var body: some View {
        switch state.step {
        case .welcome:
            GeometryReader { proxy in
                let frame = ScreenFrame(width: proxy.size.width, safeTop: proxy.safeAreaInsets.top)
                if state.hasInvite {
                    InvitePage(frame: frame, onIntent: onIntent)
                } else {
                    WelcomeCarousel(page: state.page, frame: frame, onIntent: onIntent)
                }
            }
            .background(AppColor.onboardingBackground.ignoresSafeArea())
        case .guestName:
            GuestNameStep(state: state, onIntent: onIntent, snackbar: snackbar)
                .background(AppColor.surface.ignoresSafeArea())
        }
    }
}

// ponytail: status-bar text follows the system scheme; white text over the page-1 / SCR-002 photo (as on Android)
// needs a UIHostingController hook for preferredStatusBarStyle. Add it if dark text over the sky reads badly on device.
/// Measured outside the safe area so pages can run their photo under the status bar and still place the logo.
private struct ScreenFrame {
    let width: CGFloat
    let safeTop: CGFloat
}

private struct WelcomePage {
    let image: String
    let title: String
    let body: String
}

private let welcomePages = [
    WelcomePage(image: "OnboardingItinerary", title: "onb_p1_title", body: "onb_p1_body"),
    WelcomePage(image: "OnboardingSplitExpenses", title: "onb_p2_title", body: "onb_p2_body"),
    WelcomePage(image: "OnboardingMemories", title: "onb_p3_title", body: "onb_p3_body"),
]

/// 3 pages, no wrap-around; "Bỏ qua" jumps to the last page (SCR-001 FR-13). The ViewModel owns the page.
private struct WelcomeCarousel: View {
    let page: Int
    let frame: ScreenFrame
    let onIntent: (OnboardingIntent) -> Void

    var body: some View {
        let last = page == OnboardingUiState.pageCount - 1
        VStack(spacing: 0) {
            TabView(selection: Binding(get: { page }, set: { onIntent(.pageChanged($0)) })) {
                ForEach(welcomePages.indices, id: \.self) { index in
                    WelcomePageView(index: index, frame: frame).tag(index)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
            .ignoresSafeArea(edges: .top)
            OnboardingFooter {
                PageDots(page: page, count: OnboardingUiState.pageCount)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.leading, 8)
                    .padding(.bottom, 16)
                PrimaryButton(tr(last ? "onb_sign_in" : "onb_continue")) {
                    if last { onIntent(.signInTapped) } else { withAnimation { onIntent(.nextTapped) } }
                }
                OnboardingTextButton(
                    title: tr(last ? "onb_try_guest" : "onb_skip"), color: last ? AppColor.primary : AppColor.onOnboarding
                ) {
                    if last { onIntent(.tryGuestTapped) } else { withAnimation { onIntent(.skipTapped) } }
                }
            }
        }
    }
}

private struct WelcomePageView: View {
    let index: Int
    let frame: ScreenFrame

    var body: some View {
        let page = welcomePages[index]
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                if index == 0 {
                    // Full-bleed photo under the status bar; diagonal edge + itinerary card are part of the (transparent) image.
                    Image(page.image, bundle: .module).resizable().scaledToFit()
                        .frame(width: frame.width)
                        .accessibilityHidden(true)
                        .overlay(alignment: .topLeading) { logo(onPhoto: true) }
                } else {
                    logo(onPhoto: false)
                    OnboardingInsetImage(name: page.image, width: frame.width)
                }
                VStack(alignment: .leading, spacing: Spacing.sm) {
                    if index == 2 { ComingSoonChip() }
                    Text(tr(page.title)).onboardingTitle()
                    Text(tr(page.body)).onboardingBody()
                }
                .padding(.horizontal, OnboardingMetrics.contentX)
                .padding(.top, Spacing.lg)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(alignment: .top) {
            // Page 2: butter accent 0–300pt, fading into the cream by 470pt (`color.onboarding.derived.accentGradient`).
            if index == 1 {
                LinearGradient(
                    stops: [
                        .init(color: AppColor.onboardingBackgroundAccent, location: 0),
                        .init(color: AppColor.onboardingBackgroundAccent, location: 300.0 / 470.0),
                        .init(color: AppColor.onboardingBackground, location: 1),
                    ],
                    startPoint: .top, endPoint: .bottom
                )
                .frame(height: 470)
            }
        }
    }

    /// `.onb .logo`: 8 top / 6 bottom under the status bar, 24 sides.
    private func logo(onPhoto: Bool) -> some View {
        OnboardingLogo(onPhoto: onPhoto)
            .padding(.horizontal, OnboardingMetrics.contentX)
            .padding(.top, frame.safeTop + 8)
            .padding(.bottom, 6)
    }
}

/// "Sắp ra mắt": green hue pill, 13/18 medium (photos are not built yet).
private struct ComingSoonChip: View {
    var body: some View {
        Text(tr("onb_coming_soon"))
            .font(TypeStyle.labelLarge.font(size: 13))
            .foregroundStyle(Hue.green.on)
            .padding(.horizontal, 12)
            .padding(.vertical, 4)
            .background(Hue.green.container, in: Capsule())
    }
}

/// Opened from a join link without a session: one page, no dots, invite card over the photo (FR-09, FR-14).
private struct InvitePage: View {
    let frame: ScreenFrame
    let onIntent: (OnboardingIntent) -> Void

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    OnboardingLogo(onPhoto: false)
                        .padding(.horizontal, OnboardingMetrics.contentX)
                        .padding(.top, frame.safeTop + 8)
                        .padding(.bottom, 6)
                    OnboardingInsetImage(name: "OnboardingMemories", width: frame.width)
                    InviteCard()
                        .padding(.horizontal, 20)
                        .padding(.top, -28)
                    VStack(alignment: .leading, spacing: 6) {
                        Text(tr("onb_invite_page_title")).onboardingTitle(size: 28, lineHeight: 34)
                        Text(tr("onb_invite_page_body")).onboardingBody()
                    }
                    .padding(.horizontal, OnboardingMetrics.contentX)
                    .padding(.top, 14)
                }
            }
            .ignoresSafeArea(edges: .top)
            OnboardingFooter {
                PrimaryButton(tr("onb_sign_in")) { onIntent(.signInTapped) }
                OnboardingTextButton(title: tr("onb_try_guest"), color: AppColor.primary) { onIntent(.tryGuestTapped) }
            }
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

struct GuestNameStep: View {
    let state: OnboardingUiState
    let onIntent: (OnboardingIntent) -> Void
    let snackbar: Binding<SnackbarMessage?>

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                TopBarIconButton(Icon.back, accessibilityLabel: tr("action_back")) { onIntent(.backToWelcome) }
                Spacer()
            }
            .padding(.horizontal, Spacing.xs)
            .frame(minHeight: ComponentSize.topAppBar)  // wireframe `.bar.clear` 64
            ScrollView {
                VStack(alignment: .leading, spacing: Spacing.md) {
                    Text(tr("onb_guest_title")).typeStyle(.headlineMedium).foregroundStyle(AppColor.onSurface)
                        .accessibilityAddTraits(.isHeader)
                    FormField(
                        tr("onb_display_name_label"), placeholder: tr("onb_display_name_placeholder"),
                        text: Binding(get: { state.displayName }, set: { onIntent(.nameChanged($0)) }), maxLength: 50
                    )
                    .padding(.top, Spacing.md)  // `.field` margin-top 12
                    Banner(tr("onb_guest_note"))
                }
                .padding(.horizontal, Spacing.lg)
                .padding(.top, Spacing.xs)
            }
            .snackbar(snackbar)
            StickyFooter {
                PrimaryButton(
                    tr(state.failure == nil ? "action_continue" : "onb_retry"), isLoading: state.isSubmitting
                ) { onIntent(.continueTapped) }
                .disabled(!state.canContinue)
                if !state.isOnline { OfflineNote(tr("onb_error_offline")) }
            }
        }
    }

    /// E3 error snackbar: "Chưa tạo được phiên dùng thử", why, "Thử lại" (the typed name stays).
    static func failureSnackbar(_ code: AppError.Code, retry: @escaping @MainActor () -> Void) -> SnackbarMessage {
        SnackbarMessage(reason(code), kind: .error, title: tr("onb_err_guest_title"), actionTitle: tr("onb_retry"), action: retry)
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
#Preview("Welcome · split") { OnboardingScreen(state: OnboardingPreviewData.welcomeSplit, onIntent: { _ in }) }
#Preview("Welcome · last") { OnboardingScreen(state: OnboardingPreviewData.welcomeLast, onIntent: { _ in }) }
#Preview("Welcome · invite") { OnboardingScreen(state: OnboardingPreviewData.welcomeInvite, onIntent: { _ in }) }
#Preview("Guest name") { OnboardingScreen(state: OnboardingPreviewData.guestName, onIntent: { _ in }) }
#Preview("Guest · offline") { OnboardingScreen(state: OnboardingPreviewData.guestOffline, onIntent: { _ in }) }
#Preview("Guest · error") {
    OnboardingScreen(
        state: OnboardingPreviewData.guestError, onIntent: { _ in },
        snackbar: .constant(GuestNameStep.failureSnackbar(.network) {})
    )
}
