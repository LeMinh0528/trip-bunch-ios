import CoreModel
import Foundation

public struct User: Sendable, Equatable {
    public let id: UserID
    public var displayName: String
    /// From Google, display only.
    public var email: String?
    public var isGuest: Bool
    public var defaultCurrency: CurrencyCode

    public init(id: UserID, displayName: String, email: String?, isGuest: Bool, defaultCurrency: CurrencyCode) {
        self.id = id
        self.displayName = displayName
        self.email = email
        self.isGuest = isGuest
        self.defaultCurrency = defaultCurrency
    }
}

/// Device-only appearance preference (FR-USER-05).
public enum ThemePreference: String, Sendable, CaseIterable {
    case system, light, dark
}

/// Latest personal data export (SCR-024).
public struct DataExport: Sendable, Equatable {
    public enum Status: String, Sendable { case none, processing, ready, failed, expired }

    public var status: Status
    public var downloadURL: URL?
    public var expiresAt: Date?

    public init(status: Status, downloadURL: URL? = nil, expiresAt: Date? = nil) {
        self.status = status
        self.downloadURL = downloadURL
        self.expiresAt = expiresAt
    }

    public static let none = DataExport(status: .none)
}

/// Account that already owns a Google identity when a guest tries to upgrade (409 IDENTITY_IN_USE).
public struct IdentityConflict: Sendable, Equatable {
    public let displayName: String
    public let email: String?

    public init(displayName: String, email: String?) {
        self.displayName = displayName
        self.email = email
    }
}

public enum UserRules {
    /// Display name: 1–50 characters after trimming (FR-USER-04). Returns the trimmed value or nil.
    public static func validDisplayName(_ raw: String) -> String? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        return (1...50).contains(trimmed.count) ? trimmed : nil
    }
}
