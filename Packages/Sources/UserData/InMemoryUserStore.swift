import CoreModel
import Foundation
import UserDomain

/// In-memory session/profile store. ponytail: placeholder until the generated API client + Keychain land.
actor InMemoryUserStore: AuthRepository, UserRepository {
    private let session: Broadcast<User?>
    private let export = Broadcast(DataExport.none)
    private let theme: Broadcast<ThemePreference>
    private let forceUpdate = Broadcast(false)

    init(signedIn: Bool) {
        session = Broadcast(signedIn ? User(
            id: PlaceholderSeed.me, displayName: PlaceholderSeed.meName, email: PlaceholderSeed.meEmail,
            isGuest: false, defaultCurrency: .vnd
        ) : nil)
        theme = Broadcast(ThemePreference(rawValue: UserDefaults.standard.string(forKey: Self.themeKey) ?? "") ?? .system)
    }

    private static let themeKey = "theme_preference"

    // MARK: AuthRepository

    nonisolated func observeSession() -> AsyncStream<User?> { session.stream() }

    func startGuest(displayName: String) async throws -> User {
        // TODO(api): authGuest (with device_id from Keychain)
        await simulatedLatency()
        let user = User(id: .make(), displayName: displayName, email: nil, isGuest: true, defaultCurrency: .vnd)
        session.send(user)
        return user
    }

    func signIn(googleIdToken: String) async throws -> User {
        // TODO(api): authOAuth (provider = google)
        await simulatedLatency()
        let user = User(
            id: PlaceholderSeed.me, displayName: PlaceholderSeed.meName, email: PlaceholderSeed.meEmail,
            isGuest: false, defaultCurrency: .vnd
        )
        session.send(user)
        return user
    }

    func upgradeGuest(googleIdToken: String, transferGuestData: Bool) async throws -> User {
        // TODO(api): authUpgrade (409 IDENTITY_IN_USE → AppError(.identityInUse))
        await simulatedLatency()
        guard var user = session.current else { throw AppError(.forbidden) }
        user.isGuest = false
        user.email = PlaceholderSeed.meEmail
        session.send(user)
        return user
    }

    func logout(allDevices: Bool) async throws {
        // TODO(api): authLogout
        await simulatedLatency()
        session.send(nil)
    }

    func deleteAccount(googleIdToken: String) async throws {
        // TODO(api): deleteMe
        await simulatedLatency()
        session.send(nil)
    }

    func deleteGuestData() async throws {
        // TODO(api): deleteMe
        await simulatedLatency()
        session.send(nil)
    }

    // MARK: UserRepository

    func updateProfile(displayName: String?, defaultCurrency: CurrencyCode?) async throws {
        // TODO(api): updateMe
        await simulatedLatency()
        session.update { user in
            if let displayName { user?.displayName = displayName }
            if let defaultCurrency { user?.defaultCurrency = defaultCurrency }
        }
    }

    nonisolated func observeExport() -> AsyncStream<DataExport> { export.stream() }

    func requestExport() async throws {
        // TODO(api): requestMyExport, then poll getMyExport
        await simulatedLatency()
        export.send(DataExport(status: .processing))
        try? await Task.sleep(nanoseconds: 3_000_000_000)
        export.send(DataExport(
            status: .ready, downloadURL: URL(string: "https://tripbunchapp.com/exports/placeholder.zip"),
            expiresAt: Date().addingTimeInterval(7 * 86_400)
        ))
    }

    nonisolated func observeTheme() -> AsyncStream<ThemePreference> { theme.stream() }

    func setTheme(_ value: ThemePreference) async {
        UserDefaults.standard.set(value.rawValue, forKey: Self.themeKey)
        theme.send(value)
    }

    nonisolated func observeForceUpdate() -> AsyncStream<Bool> {
        // TODO(api): set by the 426 UPGRADE_REQUIRED middleware of the Network package (FR-USER-17).
        forceUpdate.stream()
    }
}

/// Builder: one store backs both protocols (session and profile share the user row).
public func makeUserData(signedIn: Bool = true) -> (auth: any AuthRepository, user: any UserRepository) {
    let store = InMemoryUserStore(signedIn: signedIn)
    return (store, store)
}
