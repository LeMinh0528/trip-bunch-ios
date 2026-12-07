import CoreModel

/// Session and identity. Writes are online-only (ADR-014 §2.4).
public protocol AuthRepository: Sendable {
    /// Current user; nil when signed out.
    func observeSession() -> AsyncStream<User?>
    func startGuest(displayName: String) async throws -> User
    func signIn(googleIdToken: String) async throws -> User
    /// Throws `AppError(.identityInUse)` when the Google account already exists; the guest stays as it was.
    func upgradeGuest(googleIdToken: String) async throws -> User
    func logout(allDevices: Bool) async throws
    func deleteAccount(googleIdToken: String) async throws
    func deleteGuestData() async throws

    /// What the root shows over every screen because the session broke (error-states §4.1); nil = nothing.
    func observeSessionAlert() -> AsyncStream<SessionAlert?>
    /// The user read the `.guestReset` dialog.
    func dismissGuestReset()
}

/// Session problems shown over every screen (SRS-ERR-FR-08).
public enum SessionAlert: Sendable {
    /// Refresh rejected for a Google account: the App shows the normal sign-in; local data and outbox are kept until
    /// a sign-in (same user → kept and synced, another user / a guest → wiped by the DB owner check).
    case expired
    /// This device's guest was deleted after 90 days (FR-USER-15); the app already runs on a new, empty guest.
    case guestReset
}

/// Profile, export and device preferences.
public protocol UserRepository: Sendable {
    func updateProfile(displayName: String?, defaultCurrency: CurrencyCode?) async throws
    func observeExport() -> AsyncStream<DataExport>
    func requestExport() async throws
    func observeTheme() -> AsyncStream<ThemePreference>
    func setTheme(_ theme: ThemePreference) async
    /// Set when any request got 426 UPGRADE_REQUIRED (FR-USER-17); root navigation shows SCR-030 only.
    func observeForceUpdate() -> AsyncStream<Bool>
}

/// Platform sign-in (Google Sign-In SDK on iOS), implemented in the App target.
/// Throws `CancellationError` when the user closes the Google dialog (no error shown).
public protocol IdentityProvider: Sendable {
    @MainActor func googleIdToken() async throws -> String
}
