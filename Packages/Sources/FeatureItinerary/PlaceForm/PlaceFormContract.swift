import CoreModel
import CoreModelUI
import Foundation
import ItineraryDomain
import Money
import TripDomain

enum PlaceFormMode: Equatable {
    /// `dayId == nil` ⇒ Wishlist.
    case create(dayId: DayID?, startMinute: Int?)
    case edit(PlaceID)
}

/// One editable "Chi phí dự kiến" line; the amount stays text until the draft is built.
struct CostLineInput: Identifiable, Equatable {
    let id = UUID()
    var label = ""
    var amountText = ""
    var currency: CurrencyCode
    var type: CostType = .perPerson

    var isTouched: Bool { !label.isEmpty || !amountText.isEmpty }
}

struct PlaceFormUiState: Equatable {
    /// Address → map pin on the device (SCR-007 "Toạ độ"): none yet, looking up, found / pinned, or no match.
    /// `offline`: the lookup needs the network; saved places are looked up once it is back.
    enum GeoStatus: Equatable { case idle, searching, found, notFound, offline }

    enum TimeSheet: Hashable, Identifiable {
        case start, duration
        var id: Self { self }
    }

    var phase: LoadPhase = .loading
    var mode: PlaceFormMode
    var trip: Trip?
    var days: [TripDay] = []
    /// All places of the trip, for where the start wheel opens.
    var places: [Place] = []
    var editing: Place?
    var kind: PlaceKind = .place
    /// nil ⇒ Wishlist.
    var target: DayID?
    var name = ""
    var note = ""
    var url = ""
    var address = ""
    var location: GeoPoint?
    var geoStatus: GeoStatus = .idle
    /// A dropped / adjusted pin: later address edits no longer move it ("Tìm lại theo địa chỉ" does).
    var isPinManual = false
    var isPinPickerOpen = false
    var category: ExpenseCategory = .food
    var startMinute: Int?
    var durationMinutes: Int?
    var costs: [CostLineInput] = []
    var initialDraft: PlaceDraft?
    var attemptedSave = false
    var isSaving = false
    var isCategorySheetOpen = false
    var currencyPickerLine: UUID?
    var isConfirmingDelete = false
    var isDiscardConfirmVisible = false
    var timeSheet: TimeSheet?

    var isOwner: Bool { trip?.isOwner == true }
    var isEdit: Bool { editing != nil }
    /// Unsaved changes since the form opened (closing then asks PSR-11).
    var isDirty: Bool { phase == .content && initialDraft != nil && draft != initialDraft }
    var isBudgetItem: Bool { kind == .budgetItem }
    var isWishlistTarget: Bool { target == nil }
    var baseCurrency: CurrencyCode { trip?.baseCurrency ?? .vnd }
    /// "Thường dùng" of the cost-line currency picker.
    var frequentCurrencies: [CurrencyCode] { CoreModel.frequentCurrencies(default: nil, tripCurrencies: []) }
    /// Owner may switch to "Mục ngân sách" on create when the trip has days (FR-MAP-22).
    var canChooseKind: Bool { isOwner && !isEdit && !days.isEmpty }
    var isLocked: Bool {
        guard let trip else { return false }
        return trip.lockState.itineraryLocked || trip.status == .settling
    }

    var titleKey: String {
        switch (isEdit, isBudgetItem) {
        case (true, true): return "psr_title_edit_budget"
        case (true, false): return "psr_edit_title"
        default: return "psr_title"
        }
    }

    var draft: PlaceDraft {
        PlaceDraft(
            kind: kind,
            name: name,
            note: isBudgetItem ? "" : note,
            urlText: isBudgetItem ? "" : url,
            category: isBudgetItem ? .other : category,
            address: isBudgetItem ? "" : address,
            location: isBudgetItem ? nil : location.map { GeoPoint(lat: $0.lat, lng: $0.lng, manual: isPinManual) },
            locateLater: !isBudgetItem && geoStatus == .offline,
            dayId: target,
            startMinute: isBudgetItem ? nil : startMinute,
            durationMinutes: isBudgetItem ? nil : durationMinutes,
            estimatedCosts: costs.map { line in
                EstimatedCost(
                    label: isBudgetItem ? nil : line.label.trimmingCharacters(in: .whitespaces),
                    amount: Money(Currency.minorUnits(from: line.amountText, currency: line.currency) ?? 0, line.currency),
                    type: line.type
                )
            }
        )
    }

    var errors: [PlaceRules.DraftError] { PlaceRules.validate(draft) }
    var urlError: Bool { errors.contains(.urlInvalid) }
    /// Always set for a place (default 1 giờ); the wheel only produces valid values.
    var duration: Int { durationMinutes ?? 60 }
    var endMinute: Int? { startMinute.map { min($0 + duration, 1440) } }
    /// Where the start wheel opens: current value, else the slot that opened the form, else after the target day's
    /// last timed place (09:00 for the Wishlist / an empty day).
    var startSheetMinute: Int {
        if let startMinute { return startMinute }
        if case .create(_, let slot?) = mode { return slot }
        return TimelineLayout.suggestedStartMinute(places, dayId: target)
    }
    func costError(_ index: Int) -> Bool {
        guard costs.indices.contains(index), attemptedSave || costs[index].isTouched else { return false }
        return errors.contains(.costLineInvalid(index: index)) || (isBudgetItem && errors.contains(.budgetItemNeedsOneAmount))
    }

    var canSave: Bool {
        phase == .content && !isLocked && !isSaving && errors.isEmpty && (!isEdit || draft != initialDraft)
    }
}

enum PlaceFormIntent {
    case setKind(PlaceKind)
    case setTarget(DayID?)
    case setName(String)
    case setNote(String)
    case setURL(String)
    case setAddress(String)
    /// Debounced geocode result for `address`.
    case geocoded(address: String, Geocoding.Result)
    case addressFocusLost
    case relocate
    case openPinPicker
    case closePinPicker
    case pickPin(GeoPoint)
    case setCategory(ExpenseCategory)
    case openCategorySheet
    case closeCategorySheet
    case setStartMinute(Int?)
    case setDuration(Int?)
    case openTimeSheet(PlaceFormUiState.TimeSheet)
    case closeTimeSheet
    case addCost
    case removeCost(UUID)
    case setCostLabel(UUID, String)
    case setCostAmount(UUID, String)
    case setCostType(UUID, CostType)
    case openCurrency(UUID)
    case pickCurrency(CurrencyCode)
    case closeCurrency
    case save
    case close
    case requestDelete
    case confirmDelete
    case cancelDelete
    case confirmDiscard
    case cancelDiscard
}

enum PlaceFormUiEffect: Sendable {
    case close
    case snackbar(String)
}
