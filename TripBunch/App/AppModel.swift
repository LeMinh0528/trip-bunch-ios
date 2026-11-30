import AppComposition
import SwiftUI
import UserDomain

/// Root UI state: session, force-update gate, theme, selected tab, invite link waiting to be opened.
@MainActor
final class AppModel: ObservableObject {
    enum Tab: Hashable { case home, stats, settings }
    enum Session: Equatable { case loading, signedOut, signedIn }

    @Published private(set) var session: Session = .loading
    @Published private(set) var forceUpdate = false
    @Published private(set) var colorScheme: ColorScheme?
    @Published var selectedTab: Tab = .home
    /// Token from a Universal Link / QR scanned with the system camera (`/i/{token}`).
    @Published var pendingInviteToken: String?

    let homeRouter = Router()
    let statsRouter = Router()
    let settingsRouter = Router()
    let onboardingRouter = Router()

    let container: AppContainer

    init(container: AppContainer) { self.container = container }

    func observe() async {
        async let session: Void = observeSession()
        async let gate: Void = observeForceUpdate()
        async let theme: Void = observeTheme()
        async let sync: Void = container.runSync()
        _ = await (session, gate, theme, sync)
    }

    func handle(url: URL) {
        if let token = container.inviteLinks.token(in: url.absoluteString) { pendingInviteToken = token }
    }

    private func observeSession() async {
        for await user in container.auth.observeSession() {
            let next: Session = user == nil ? .signedOut : .signedIn
            if next != session {
                // A new session starts from clean stacks (SCR-024 logout / SCR-001 → Home).
                [homeRouter, statsRouter, settingsRouter, onboardingRouter].forEach {
                    $0.dismissModal()
                    $0.path.removeAll()
                }
                selectedTab = .home
            }
            session = next
            #if DEBUG
            openDebugScreen()
            #endif
        }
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
