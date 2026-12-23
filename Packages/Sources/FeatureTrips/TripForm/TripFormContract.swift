import CoreModel
import TripDomain

enum TripFormSheet: String, Identifiable {
    case icon, currency, dates, timezone
    var id: String { rawValue }
}

struct TripFormUiState: Equatable {
    var mode: TripFormMode
    var isLoading: Bool
    /// E7: trip deleted or no longer a member (edit).
    var notFound = false
    var draft: TripDraft
    var ownerName = ""
    var isDetailsExpanded: Bool
    /// Edit only: trip has expenses (FR-TRIP-03).
    var currencyLocked = false
    /// Edit of a settling trip: start / end dates can no longer change (the rest of the form stays as is).
    var datesLocked = false
    var isOnline = true
    var isSubmitting = false
    var isDirty = false
    var sheet: TripFormSheet?
    var isDiscardConfirmVisible = false
    /// Edit: new dates drop days that hold places → "Chuyến đi còn n ngày" / "Bỏ ngày của chuyến đi?" before saving.
    var shrink: PreviewDateChangeUseCase.Shrink?
    /// Saved edit sent these places to the Wishlist: listed before the form closes (FR-MAP-01).
    var movedToWishlist: [String] = []
    /// The 8 icons of the form row: picked-from-sheet icons move to the front (SCR-004 `iconRow`).
    var iconRow: [TripIconKey] = TripIconKey.quickPicks
    /// "Thường dùng" of the currency sheet (max 5).
    var frequentCurrencies = CoreModel.frequentCurrencies(default: nil, tripCurrencies: [])
    /// Earliest date of the dates sheet: today − 2 months, or the saved start when earlier (edit).
    var savedStartDate: LocalDate?

    var isCreate: Bool { mode == .create }
    /// Draft as submitted: empty "+ Thêm người" rows are ignored.
    var cleanedDraft: TripDraft {
        var cleaned = draft
        cleaned.placeholderNames = draft.placeholderNames.filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }
        return cleaned
    }

    var errors: [TripRules.DraftError] { TripRules.validate(cleanedDraft, ownerName: isCreate ? ownerName : nil) }
    var canSave: Bool { errors.isEmpty && isOnline && !isSubmitting && !isLoading }

    /// Live duplicate-name error of a member row (FR-MEM-04): same name as the owner or an earlier row.
    func isDuplicateMember(at index: Int) -> Bool {
        guard draft.placeholderNames.indices.contains(index) else { return false }
        let name = draft.placeholderNames[index]
        guard !name.trimmingCharacters(in: .whitespaces).isEmpty else { return false }
        return TripRules.isNameTaken(name, in: [ownerName] + draft.placeholderNames[..<index])
    }

    var datesError: Bool { errors.contains(.endBeforeStart) }
}

enum TripFormIntent {
    case titleChanged(String)
    case messageChanged(String)
    case iconSelected(TripIconKey)
    /// From the full picker: selects, moves the icon to the front of the row and closes the sheet.
    case iconPicked(TripIconKey)
    case datesChosen(start: LocalDate?, end: LocalDate?)
    case timezoneSelected(String)
    case colorSelected(TripColorKey)
    case currencySelected(CurrencyCode)
    case openSheet(TripFormSheet)
    case dismissSheet
    case memberNameChanged(index: Int, name: String)
    case addMember
    case removeMember(index: Int)
    case toggleDetails
    case destinationChanged(String)
    case save
    case closeTapped
    case confirmDiscard
    case cancelDiscard
    case confirmShrink
    case cancelShrink
    case movedToWishlistSeen
}

enum TripFormUiEffect: Sendable {
    case created(TripID)
    case close
    case error(String)
}
