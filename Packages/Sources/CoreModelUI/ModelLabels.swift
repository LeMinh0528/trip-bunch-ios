import CoreModel
import DesignSystem

extension TripIconKey {
    /// SF Symbol for the trip icon (design-system README §4; keys beyond the first 16 are proposals).
    public var symbol: String {
        switch self {
        case .plane: "airplane"
        case .car: "car"
        case .motorbike: "scooter"
        case .bus: "bus"
        case .train: "tram"
        case .ship: "ferry"
        case .bicycle: "bicycle"
        case .cableCar: "cablecar"
        case .beach: "beach.umbrella"
        case .island: "sailboat"
        case .mountain: "mountain.2"
        case .snow: "snowflake"
        case .forest: "tree"
        case .lake: "water.waves"
        case .desert: "sun.max"
        case .countryside: "leaf"
        case .city: "building.2"
        case .temple: "building.columns"
        case .castle: "crown"
        case .amusementPark: "ticket"
        case .camping: "tent"
        case .hiking: "figure.hiking"
        case .backpack: "backpack"
        case .food: "fork.knife"
        case .coffee: "cup.and.saucer"
        case .shopping: "bag"
        case .diving: "figure.pool.swim"
        case .fishing: "fish"
        case .ski: "figure.skiing.downhill"
        case .golf: "figure.golf"
        case .spa: "sparkles"
        case .camera: "camera"
        case .party: "party.popper"
        case .birthday: "birthday.cake"
        case .honeymoon: "heart"
        case .family: "figure.2.and.child.holdinghands"
        case .business: "briefcase"
        case .graduation: "graduationcap"
        case .lunarNewYear: "gift"
        case .christmas: "star"
        }
    }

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
