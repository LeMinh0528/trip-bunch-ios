import CoreModel
import Foundation
import NetworkClient
import UserDomain

/// Session and profile. Guest / Google sign-in, upgrade, logout and `GET /me` go to the backend; tokens and the last
/// known user live in the Keychain (`NetworkClient.SessionStore`), so a reopened app shows its session offline (ONB-01).
/// ponytail: profile edit, account deletion and the data export stay in-memory until the backend implements them.
actor UserStore: AuthRepository, UserRepository {
    private let api: APIClient
    private let session: Broadcast<User?>
    private let export = Broadcast(DataExport.none)
    private let theme: Broadcast<ThemePreference>

    init(api: APIClient) {
        self.api = api
        session = Broadcast(api.session.initial.map { Self.user($0.user) })
        theme = Broadcast(ThemePreference(rawValue: UserDefaults.standard.string(forKey: Self.themeKey) ?? "") ?? .system)
    }

    private static let themeKey = "theme_preference"

    /// Session replaced by the refresh middleware (new guest / signed out), then a fresh profile if signed in.
    func start() async {
        Task { [api, session] in
            for await next in api.session.replaced { session.send(next.map { Self.user($0.user) }) }
        }
        guard session.current != nil,
              let me = try? await api.call({ try await $0.getMe().ok.body.json }) else { return }
        await api.session.saveUser(me)
        session.send(Self.user(me))
    }

    // MARK: AuthRepository

    nonisolated func observeSession() -> AsyncStream<User?> { session.stream() }

    func startGuest(displayName: String) async throws -> User {
        let new = try await api.call {
            try await $0.authGuest(body: .json(.init(
                deviceId: SessionStore.deviceID(), displayName: displayName, locale: .init(rawValue: Self.locale)
            ))).ok.body.json
        }
        return await signedIn(new)
    }

    func signIn(googleIdToken: String) async throws -> User {
        await signedIn(try await oauth(googleIdToken))
    }

    /// 409 IDENTITY_IN_USE comes out as `AppError(.identityInUse)`; the guest session is untouched.
    func upgradeGuest(googleIdToken: String) async throws -> User {
        let new = try await api.call {
            try await $0.authUpgrade(body: .json(.init(provider: .google, idToken: googleIdToken))).ok.body.json
        }
        return await signedIn(new)
    }

    /// Server first: if it fails the session stays (PRF-05), so it can still be revoked later.
    func logout(allDevices: Bool) async throws {
        _ = try await api.call { try await $0.authLogout(body: .json(.init(allDevices: allDevices))).noContent }
        await signedOut()
    }

    func deleteAccount(googleIdToken: String) async throws {
        // TODO(api): deleteMe (backend returns NOT_IMPLEMENTED); only the local session is dropped.
        await simulatedLatency()
        await signedOut()
    }

    func deleteGuestData() async throws {
        // TODO(api): deleteMe (backend returns NOT_IMPLEMENTED); only the local session is dropped.
        await simulatedLatency()
        await signedOut()
    }

    nonisolated func observeSessionAlert() -> AsyncStream<SessionAlert?> {
        let store = api.session
        return AsyncStream { continuation in
            let task = Task {
                await withTaskGroup(of: Void.self) { group in
                    group.addTask { for await _ in store.expired.stream() { continuation.yield(Self.alert(store)) } }
                    group.addTask { for await _ in store.guestReset.stream() { continuation.yield(Self.alert(store)) } }
                }
                continuation.finish()
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }

    private static func alert(_ store: SessionStore) -> SessionAlert? {
        store.expired.current ? .expired : store.guestReset.current ? .guestReset : nil
    }

    nonisolated func dismissGuestReset() { api.session.guestReset.send(false) }

    // MARK: UserRepository

    func updateProfile(displayName: String?, defaultCurrency: CurrencyCode?) async throws {
        // TODO(api): updateMe (backend returns NOT_IMPLEMENTED)
        await simulatedLatency()
        session.update { user in
            if let displayName { user?.displayName = displayName }
            if let defaultCurrency { user?.defaultCurrency = defaultCurrency }
        }
    }

    nonisolated func observeExport() -> AsyncStream<DataExport> { export.stream() }

    func requestExport() async throws {
        // TODO(api): requestMyExport, then poll getMyExport (backend returns NOT_IMPLEMENTED)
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

    nonisolated func observeForceUpdate() -> AsyncStream<Bool> { api.upgradeRequired.stream() }

    // MARK: Helpers

    private func signedIn(_ new: SessionStore.Stored) async -> User {
        let user = Self.user(new.user)
        // Expired (error-states §4.1): the DB still holds the last user's data and outbox. Publish the new user before
        // `save` lifts the expiry, so the App's owner check wipes them (another user) before requests resume.
        if api.session.expired.current { session.send(user) }
        await api.session.save(new)
        session.send(user)
        return user
    }

    private func oauth(_ googleIdToken: String) async throws -> SessionStore.Stored {
        try await api.call {
            try await $0.authOAuth(path: .init(provider: .google), body: .json(.init(
                idToken: googleIdToken, deviceId: SessionStore.deviceID(), locale: .init(rawValue: Self.locale)
            ))).ok.body.json
        }
    }

    private func signedOut() async {
        await api.session.save(nil)
        session.send(nil)
    }

    /// App language sent on guest / first Google sign-in (FR-USER-04).
    private static var locale: String { Bundle.main.preferredLocalizations.first == "en" ? "en" : "vi" }

    private static func user(_ u: Components.Schemas.User) -> User {
        User(id: UserID(u.id), displayName: u.displayName, email: u.email, isGuest: u.isGuest,
             defaultCurrency: CurrencyCode(u.defaultCurrency))
    }
}

/// Builder: one store backs both protocols (session and profile share the user row).
package func makeUserData(api: APIClient) -> (auth: any AuthRepository, user: any UserRepository) {
    let store = UserStore(api: api)
    Task { await store.start() }
    return (store, store)
}
