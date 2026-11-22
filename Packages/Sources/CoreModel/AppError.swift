/// Error surfaced to presentation. UI branches on `code` only, never on a message (CODING_RULES §5.3).
public struct AppError: Error, Sendable, Equatable {
    public enum Code: String, Sendable {
        /// Online-only action attempted while offline (E2).
        case offline
        /// Connection lost mid-request (E3).
        case network
        case server
        case rateLimited
        case notFound
        case gone
        case forbidden
        case tripLocked
        case invalidTransition
        case memberHasBalance
        case placeholderTaken
        case nameTaken
        case identityInUse
        case validation
        case versionConflict
        case localWriteFailed
    }

    public let code: Code
    /// Structured details from the server (`details` of the error body), e.g. amounts or names.
    public let details: [String: String]

    public init(_ code: Code, details: [String: String] = [:]) {
        self.code = code
        self.details = details
    }
}
