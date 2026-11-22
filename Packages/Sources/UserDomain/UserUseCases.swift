import CoreModel

public struct StartGuestSessionUseCase: Sendable {
    private let auth: any AuthRepository
    public init(auth: any AuthRepository) { self.auth = auth }

    public func callAsFunction(displayName: String) async throws -> User {
        guard let name = UserRules.validDisplayName(displayName) else { throw AppError(.validation) }
        return try await auth.startGuest(displayName: name)
    }
}

public struct SignInWithGoogleUseCase: Sendable {
    private let auth: any AuthRepository
    private let identity: any IdentityProvider
    public init(auth: any AuthRepository, identity: any IdentityProvider) {
        self.auth = auth
        self.identity = identity
    }

    public func callAsFunction() async throws -> User {
        try await auth.signIn(googleIdToken: identity.googleIdToken())
    }
}

/// Guest → account keeping local data (FR-USER-13/14). Pass the token again with `transferGuestData`
/// after the user confirmed the transfer dialog, so Google is not asked twice.
public struct UpgradeGuestUseCase: Sendable {
    /// `AppError.details` key holding the id_token when the upgrade fails with `identityInUse`.
    public static let tokenKey = "id_token"
    private let auth: any AuthRepository
    private let identity: any IdentityProvider
    public init(auth: any AuthRepository, identity: any IdentityProvider) {
        self.auth = auth
        self.identity = identity
    }

    public func callAsFunction(existingToken: String? = nil, transferGuestData: Bool = false) async throws -> (User, String) {
        let token: String
        if let existingToken { token = existingToken } else { token = try await identity.googleIdToken() }
        do {
            return (try await auth.upgradeGuest(googleIdToken: token, transferGuestData: transferGuestData), token)
        } catch let error as AppError where error.code == .identityInUse {
            // Keep the token so the transfer confirmation resends it without asking Google again.
            throw AppError(.identityInUse, details: error.details.merging([Self.tokenKey: token]) { current, _ in current })
        }
    }
}

public struct LogoutUseCase: Sendable {
    private let auth: any AuthRepository
    public init(auth: any AuthRepository) { self.auth = auth }
    public func callAsFunction(allDevices: Bool) async throws { try await auth.logout(allDevices: allDevices) }
}

/// Account deletion requires a fresh Google sign-in of the same account (SCR-024).
public struct DeleteAccountUseCase: Sendable {
    private let auth: any AuthRepository
    private let identity: any IdentityProvider
    public init(auth: any AuthRepository, identity: any IdentityProvider) {
        self.auth = auth
        self.identity = identity
    }

    public func callAsFunction() async throws {
        try await auth.deleteAccount(googleIdToken: identity.googleIdToken())
    }
}

/// Guest has no logout: deleting the data is confirmed by typing the confirm word.
public struct DeleteGuestDataUseCase: Sendable {
    private let auth: any AuthRepository
    public init(auth: any AuthRepository) { self.auth = auth }

    public func callAsFunction(typed: String, confirmWord: String) async throws {
        guard typed.trimmingCharacters(in: .whitespaces) == confirmWord else { throw AppError(.validation) }
        try await auth.deleteGuestData()
    }
}

public struct UpdateDisplayNameUseCase: Sendable {
    private let users: any UserRepository
    public init(users: any UserRepository) { self.users = users }

    public func callAsFunction(_ raw: String) async throws {
        guard let name = UserRules.validDisplayName(raw) else { throw AppError(.validation) }
        try await users.updateProfile(displayName: name, defaultCurrency: nil)
    }
}

public struct UpdateDefaultCurrencyUseCase: Sendable {
    private let users: any UserRepository
    public init(users: any UserRepository) { self.users = users }
    public func callAsFunction(_ currency: CurrencyCode) async throws {
        try await users.updateProfile(displayName: nil, defaultCurrency: currency)
    }
}

public struct RequestDataExportUseCase: Sendable {
    private let users: any UserRepository
    public init(users: any UserRepository) { self.users = users }
    public func callAsFunction() async throws { try await users.requestExport() }
}

public struct SetThemeUseCase: Sendable {
    private let users: any UserRepository
    public init(users: any UserRepository) { self.users = users }
    public func callAsFunction(_ theme: ThemePreference) async { await users.setTheme(theme) }
}
