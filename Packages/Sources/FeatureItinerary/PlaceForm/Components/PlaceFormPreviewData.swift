import CoreModel
import ItineraryDomain

extension PreviewData {
    static func placeForm(_ mode: PlaceFormMode, role: MemberRole = .owner, kind: PlaceKind = .place,
                          status: TripStatus = .ongoing) -> PlaceFormUiState {
        let snap = snapshot(role: role, status: status)
        var state = PlaceFormUiState(mode: mode)
        state.trip = snap.trip
        state.days = snap.overview.days.map(\.day)
        state.phase = .content
        state.kind = kind
        if case .create(let day, let minute) = mode {
            state.target = role == .owner ? day : nil
            state.startMinute = minute
        }
        state.name = kind == .budgetItem ? "Thuê xe máy" : "Đỉnh Langbiang"
        state.url = "langbiang.vn"
        state.costs = [CostLineInput(label: "Vé vào cổng", amountText: "30000", currency: .vnd, type: .perPerson)]
        return state
    }

    static var placeFormOwnerDay: PlaceFormUiState { placeForm(.create(dayId: day2, startMinute: 720)) }
    static var placeFormParticipant: PlaceFormUiState { placeForm(.create(dayId: nil, startMinute: nil), role: .participant) }
    static var placeFormBudgetItem: PlaceFormUiState { placeForm(.create(dayId: day2, startMinute: nil), kind: .budgetItem) }
    static var placeFormLocked: PlaceFormUiState { placeForm(.create(dayId: day2, startMinute: nil), status: .settled) }
}
