import CoreModel
import Foundation

/// Field rules of SCR-004 / FR-TRIP-01 and FR-MEM-04.
public enum TripRules {
    /// Itinerary days for these dates: start…end inclusive; start only keeps the current count (at least 1); no start ⇒ 0.
    public static func dayCount(start: LocalDate?, end: LocalDate?, current: Int) -> Int {
        guard let start else { return 0 }
        guard let end else { return max(current, 1) }
        return max(start.days(until: end) + 1, 1)
    }

    public enum DraftError: Error, Equatable, Sendable {
        case titleLength
        case descriptionLength
        case destinationLength
        case endBeforeStart
        case endWithoutStart
        case memberNameLength(index: Int)
        case duplicateMemberName(index: Int)
    }

    public static func validate(_ draft: TripDraft, ownerName: String?) -> [DraftError] {
        var errors: [DraftError] = []
        if !(1...100).contains(trimmed(draft.title).count) { errors.append(.titleLength) }
        if !(1...2000).contains(trimmed(draft.description).count) { errors.append(.descriptionLength) }
        if trimmed(draft.destinationName).count > 100 { errors.append(.destinationLength) }
        if draft.endDate != nil && draft.startDate == nil { errors.append(.endWithoutStart) }
        if let start = draft.startDate, let end = draft.endDate, end < start { errors.append(.endBeforeStart) }
        var seen = Set<String>()
        if let ownerName { seen.insert(normalized(ownerName)) }
        for (index, name) in draft.placeholderNames.enumerated() {
            guard isValidMemberName(name) else {
                errors.append(.memberNameLength(index: index))
                continue
            }
            if !seen.insert(normalized(name)).inserted { errors.append(.duplicateMemberName(index: index)) }
        }
        return errors
    }

    /// Placeholder / member names: 1–50 after trim.
    public static func isValidMemberName(_ name: String) -> Bool { (1...50).contains(trimmed(name).count) }

    /// Case-insensitive uniqueness within a trip (FR-MEM-04).
    public static func isNameTaken(_ name: String, in names: [String]) -> Bool {
        let target = normalized(name)
        return names.contains { normalized($0) == target }
    }

    static func trimmed(_ text: String) -> String { text.trimmingCharacters(in: .whitespacesAndNewlines) }
    static func normalized(_ text: String) -> String { trimmed(text).lowercased() }
}

/// Status transitions the Owner may make (Domain Requirements §2.2); never on an archived trip.
extension Trip {
    public var canStart: Bool { canChangeStatus && status == .planning }
    public var canEnd: Bool { canChangeStatus && (status == .planning || status == .ongoing) }
    public var canReopen: Bool { canChangeStatus && (status == .settling || status == .settled) }
    private var canChangeStatus: Bool { isOwner && !isArchived }
}

/// Recognises TripBunch invite links (SCR-031 §1.3): `<web host>/i/{token}` with or without scheme,
/// also inside a pasted message (first match wins). The host is the build environment's web host
/// (`tripbunchapp.com` prod, `alpha.tripbunchapp.com` alpha), so each build only accepts its own environment's links.
public struct InviteLinkParser: Sendable {
    private let pattern: String

    public init(webBaseURL: URL) {
        let host = NSRegularExpression.escapedPattern(for: webBaseURL.host() ?? "")
        // The lookbehind stops prod's `tripbunchapp.com` from matching inside `alpha.tripbunchapp.com`.
        pattern = #"(?:https?://)?(?<![A-Za-z0-9.-])(?:www\.)?"# + host + #"/i/([A-Za-z0-9_-]{8,64})"#
    }

    public func token(in text: String) -> String? {
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) else { return nil }
        let range = NSRange(text.startIndex..., in: text)
        guard let match = regex.firstMatch(in: text, range: range),
              let tokenRange = Range(match.range(at: 1), in: text) else { return nil }
        return String(text[tokenRange])
    }
}
