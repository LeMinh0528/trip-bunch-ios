import CoreModel
import DesignSystem

extension TripIconKey {
    /// SF Symbol of the trip icon (`trip-icons.json` `sf_symbol`, generated into `Tokens.tripIconSymbols`).
    public var symbol: String { Tokens.tripIconSymbols[rawValue] ?? "airplane" }

    /// Localized label (`trf_icon_*`).
    public var label: String { tr("trf_icon_\(rawValue)") }
}

extension TripIconKey.Group {
    public var label: String { tr("trf_icon_group_\(rawValue)") }
}

extension TripColorKey {
    public var label: String { tr("trf_color_\(rawValue)") }
}

extension ExpenseCategory {
    /// SF Symbol for the Lucide icon of SCR-011 §1.1.
    public var symbol: String {
        switch self {
        case .food: "fork.knife"
        case .drinks: "takeoutbag.and.cup.and.straw"
        case .coffee: "cup.and.saucer"
        case .groceries: "basket"
        case .stay: "bed.double"
        case .flight: "airplane"
        case .coach: "tram"
        case .transport: "bus"
        case .rental: "key"
        case .fuel: "fuelpump"
        case .sight: "building.columns"
        case .entertainment: "music.note"
        case .activity: "ticket"
        case .tour: "flag"
        case .shopping: "bag"
        case .gift: "gift"
        case .spa: "sparkles"
        case .health: "pills"
        case .laundry: "washer"
        case .telecom: "simcard"
        case .visa: "person.text.rectangle"
        case .insurance: "checkmark.shield"
        case .tips: "dollarsign.circle"
        case .fees: "doc.plaintext"
        case .other: "square.grid.2x2"
        }
    }

    /// Localized label (`exf_category_*`).
    public var label: String { tr("exf_category_\(rawValue)") }
}

extension ExpenseCategory.Group {
    public var label: String {
        switch self {
        case .foodStay: tr("exf_category_group_food_stay")
        case .travel: tr("exf_category_group_travel")
        case .fun: tr("exf_category_group_fun")
        case .personal: tr("exf_category_group_personal")
        case .services: tr("exf_category_group_services")
        }
    }
}

extension TripStatus {
    /// Status label of SCR-028 (`trd_status_*`).
    public var label: String { tr("trd_status_\(rawValue)") }
}

extension MemberRole {
    public var label: String { tr(self == .owner ? "mem_role_owner" : "mem_role_participant") }
}
