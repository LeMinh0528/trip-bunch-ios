import Foundation

/// Typed entity id. Ids are UUID v7 strings (Data Contracts §1.1), lowercase, so string order = time order
/// and `<` gives the "member_id ascending" tie-break used by the money algorithms.
public struct Identifier<Tag>: Hashable, Comparable, Sendable, Codable, CustomStringConvertible {
    public let rawValue: String

    public init(_ rawValue: String) { self.rawValue = rawValue }

    /// New client-side id (UUID v7: 48-bit unix ms + version/variant + random).
    public static func make(now: Date = Date()) -> Identifier { Identifier(UUIDv7.make(now: now)) }

    public static func < (lhs: Identifier, rhs: Identifier) -> Bool { lhs.rawValue < rhs.rawValue }
    public var description: String { rawValue }

    public init(from decoder: Decoder) throws { rawValue = try decoder.singleValueContainer().decode(String.self) }
    public func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(rawValue)
    }
}

public enum UserTag {}
public enum TripTag {}
public enum MemberTag {}
public enum DayTag {}
public enum PlaceTag {}
public enum ExpenseTag {}
public enum SettlementTag {}
public enum JoinRequestTag {}
public enum HistoryEventTag {}
public enum MutationTag {}

public typealias UserID = Identifier<UserTag>
public typealias TripID = Identifier<TripTag>
public typealias MemberID = Identifier<MemberTag>
public typealias DayID = Identifier<DayTag>
public typealias PlaceID = Identifier<PlaceTag>
public typealias ExpenseID = Identifier<ExpenseTag>
public typealias SettlementID = Identifier<SettlementTag>
public typealias JoinRequestID = Identifier<JoinRequestTag>
public typealias HistoryEventID = Identifier<HistoryEventTag>
public typealias MutationID = Identifier<MutationTag>

enum UUIDv7 {
    static func make(now: Date) -> String {
        let millis = UInt64(max(0, now.timeIntervalSince1970 * 1000))
        var bytes = [UInt8](repeating: 0, count: 16)
        for i in 0..<6 { bytes[i] = UInt8(truncatingIfNeeded: millis >> (40 - 8 * UInt64(i))) }
        var rng = SystemRandomNumberGenerator()
        for i in 6..<16 { bytes[i] = rng.next() }
        bytes[6] = (bytes[6] & 0x0F) | 0x70 // version 7
        bytes[8] = (bytes[8] & 0x3F) | 0x80 // RFC 4122 variant
        let hex = bytes.map { String(format: "%02x", $0) }.joined()
        let parts = [hex.prefix(8), hex.dropFirst(8).prefix(4), hex.dropFirst(12).prefix(4),
                     hex.dropFirst(16).prefix(4), hex.dropFirst(20)]
        return parts.joined(separator: "-")
    }
}
