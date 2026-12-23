import AppComposition
import SwiftUI
import UserDomain

/// Root UI state: session, force-update gate, theme, selected tab, invite link waiting to be opened.
@MainActor
final class AppModel: ObservableObject {
    enum Tab: Hashable { case home, stats, settings }
    /// An expired Google session counts as `signedOut` (error-states §4.1); its local data stays until the next sign-in.
    enum Session: Equatable { case loading, signedOut, signedIn }

    @Published private(set) var session: Session = .loading
    @Published private(set) var forceUpdate = false
    @Published private(set) var colorScheme: ColorScheme?
    /// SCR-001 shows once per install (device-only); then the signed-out root is SCR-002.
    @Published private(set) var onboardingSeen = UserDefaults.standard.bool(forKey: AppModel.onboardingSeenKey)
    @Published var selectedTab: Tab = .home
    /// Token from a Universal Link / QR scanned with the system camera (`/i/{token}`).
    @Published var pendingInviteToken: String?

    let homeRouter = Router()
    let statsRouter = Router()
    let settingsRouter = Router()
    let onboardingRouter = Router()
    /// In-app banners over the signed-in UI.
    let banners = InAppNotifier()

    let container: AppContainer
    /// nil until each stream's first value: a cold start with an expired session never flashes Home.
    private var hasUser: Bool?
    private var isExpired: Bool?

    private static let onboardingSeenKey = "onboarding_seen"

    init(container: AppContainer) { self.container = container }

    func observe() async {
        async let session: Void = observeSession()
        async let gate: Void = observeForceUpdate()
        async let theme: Void = observeTheme()
        async let sync: Void = container.runSync()
        async let alert: Void = observeSessionAlert()
        _ = await (session, gate, theme, sync, alert)
    }

    /// Onboarding "Bắt đầu", or a join link opened without a session: the signed-out root becomes SCR-002.
    func markOnboardingSeen() {
        UserDefaults.standard.set(true, forKey: Self.onboardingSeenKey)
        onboardingSeen = true
    }

    /// Clean stacks on the Home tab: a new session (SCR-024 logout / SCR-001 → Home), an account switch or a new guest
    /// after the 90-day cleanup (error-states §4.1).
    func goHome() {
        [homeRouter, statsRouter, settingsRouter, onboardingRouter].forEach {
            $0.dismissModal()
            $0.path.removeAll()
        }
        selectedTab = .home
    }

    func handle(url: URL) {
        guard let token = container.inviteLinks.token(in: url.absoluteString) else { return }
        pendingInviteToken = token
        if session != .signedIn { markOnboardingSeen() }
    }

    private func observeSession() async {
        for await user in container.auth.observeSession() {
            hasUser = user != nil
            updateSession()
            #if DEBUG
            openDebugScreen()
            #endif
        }
    }

    private func observeSessionAlert() async {
        for await alert in container.auth.observeSessionAlert() {
            isExpired = alert == .expired
            updateSession()
        }
    }

    private func updateSession() {
        guard let hasUser, let isExpired else { return }
        let next: Session = !hasUser || isExpired ? .signedOut : .signedIn
        if next != session { goHome() }
        session = next
        // Had a session = past onboarding (also installs from before the flag): signing out lands on SCR-002.
        if hasUser && !onboardingSeen { markOnboardingSeen() }
    }

    private func observeForceUpdate() async {
        for await flag in container.user.observeForceUpdate() { forceUpdate = flag }
    }

    private func observeTheme() async {
        for await theme in container.user.observeTheme() {
            colorScheme = switch theme {
            case .system: nil
            case .light: .light
            case .dark: .dark
            }
        }
    }
}
