import CoreModel
import TripDomain

enum TripFormSheet: String, Identifiable {
    case icon, currency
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
    var isOnline = true
    var isSubmitting = false
    var isDirty = false
    var sheet: TripFormSheet?
    var isDiscardConfirmVisible = false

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
    case colorSelected(TripColorKey)
    case currencySelected(CurrencyCode)
    case openSheet(TripFormSheet)
    case dismissSheet
    case memberNameChanged(index: Int, name: String)
    case addMember
    case removeMember(index: Int)
    case toggleDetails
    case startDateChanged(LocalDate?)
    case endDateChanged(LocalDate?)
    case destinationChanged(String)
    case save
    case closeTapped
    case confirmDiscard
    case cancelDiscard
}

enum TripFormUiEffect: Sendable {
    case created(TripID)
    case close
    case error(String)
}
