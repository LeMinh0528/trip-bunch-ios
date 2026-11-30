/// Trip lifecycle (Domain Requirements §2.2). `archived` is a separate flag (`archivedAt`), not a status.
public enum TripStatus: String, Sendable, Codable, CaseIterable {
    case planning, ongoing, settling, settled
}

public enum MemberRole: String, Sendable, Codable {
    case owner, participant
}

/// 40 trip icon keys in 4 groups (Domain Requirements §2.4.0). Raw value = API key.
public enum TripIconKey: String, Sendable, Codable, CaseIterable {
    // Getting around
    case plane, car, motorbike, bus, train, ship, bicycle, cableCar = "cable_car"
    // Destinations
    case beach, island, mountain, snow, forest, lake, desert, countryside, city, temple, castle
    case amusementPark = "amusement_park"
    // Activities
    case camping, hiking, backpack, food, coffee, shopping, diving, fishing, ski, golf, spa, camera
    // Special occasions
    case party, birthday, honeymoon, family, business, graduation, lunarNewYear = "lunar_new_year", christmas

    public enum Group: String, Sendable, CaseIterable { case transport, destination, activity, occasion }

    public var group: Group {
        switch self {
        case .plane, .car, .motorbike, .bus, .train, .ship, .bicycle, .cableCar: .transport
        case .beach, .island, .mountain, .snow, .forest, .lake, .desert, .countryside, .city, .temple, .castle,
             .amusementPark: .destination
        case .camping, .hiking, .backpack, .food, .coffee, .shopping, .diving, .fishing, .ski, .golf, .spa,
             .camera: .activity
        case .party, .birthday, .honeymoon, .family, .business, .graduation, .lunarNewYear, .christmas: .occasion
        }
    }

    /// First row of the form (SCR-004): 8 quick icons.
    public static let quickPicks: [TripIconKey] = [.plane, .beach, .mountain, .camping, .city, .car, .train, .ship]
}

/// 20 trip colours (Domain Requirements §2.4.0). Display values live in DesignSystem.
public enum TripColorKey: String, Sendable, Codable, CaseIterable {
    case red, orange, amber, yellow, lime, green, emerald, teal, cyan, sky
    case blue, indigo, violet, purple, fuchsia, pink, rose, brown, slate, graphite
}

/// 25 categories, enum order = display order (FR-EXP-02). Shared by expenses and places.
public enum ExpenseCategory: String, Sendable, Codable, CaseIterable {
    case food, drinks, coffee, groceries, stay
    case flight, coach, transport, rental, fuel
    case sight, entertainment, activity, tour
    case shopping, gift, spa, health, laundry
    case telecom, visa, insurance, tips, fees, other

    public enum Group: String, Sendable, CaseIterable { case foodStay, travel, fun, personal, services }

    public var group: Group {
        switch self {
        case .food, .drinks, .coffee, .groceries, .stay: .foodStay
        case .flight, .coach, .transport, .rental, .fuel: .travel
        case .sight, .entertainment, .activity, .tour: .fun
        case .shopping, .gift, .spa, .health, .laundry: .personal
        case .telecom, .visa, .insurance, .tips, .fees, .other: .services
        }
    }

    /// Fixed quick row of the expense form (FR-EXP-02).
    public static let quickRow: [ExpenseCategory] = [.food, .drinks, .stay, .transport]

    /// The quick row as shown: the selected category first, then the others, 4 in all.
    public static func quickRow(selected: ExpenseCategory) -> [ExpenseCategory] {
        [selected] + quickRow.filter { $0 != selected }.prefix(3)
    }
}

public enum ExpenseKind: String, Sendable, Codable {
    case expense, transfer
}

public enum SplitMethod: String, Sendable, Codable, CaseIterable {
    case equal, exact, percent, shares
}

public enum PlaceKind: String, Sendable, Codable {
    case place
    case budgetItem = "budget_item"
}

public enum CostType: String, Sendable, Codable {
    case total
    case perPerson = "per_person"
}

/// Per-entity sync badge (FR-SYNC-05).
public enum SyncStatus: String, Sendable, Codable {
    case synced, pending, rejected
}

/// Why the server rejected an offline write (E5).
public enum RejectReason: String, Sendable, Codable {
    case tripLocked, archived, forbidden, validation, notMember
}
