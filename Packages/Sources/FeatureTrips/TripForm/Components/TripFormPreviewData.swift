import CoreModel
import Foundation
import TripDomain

enum TripFormPreviewData {
    private static func draft() -> TripDraft {
        TripDraft(title: "Đà Lạt cuối tuần", description: "Tập trung 6h sáng.", icon: .plane, color: .blue,
                  timezone: TimeZone.current.identifier, baseCurrency: .vnd, placeholderNames: ["Lan", "Phúc"])
    }

    static let create = TripFormUiState(mode: .create, isLoading: false, draft: draft(), ownerName: "Minh", isDetailsExpanded: false)

    static let createDetails: TripFormUiState = {
        var state = create
        state.draft.placeholderNames = ["Lan", "minh"]
        state.draft.startDate = PreviewSamples.today
        state.draft.endDate = PreviewSamples.today.adding(days: 2)
        state.draft.destinationName = "Đà Lạt"
        state.isDetailsExpanded = true
        return state
    }()

    static let edit = TripFormUiState(
        mode: .edit(PreviewSamples.dalat.id), isLoading: false, draft: TripDraft(editing: PreviewSamples.dalat),
        isDetailsExpanded: true, currencyLocked: true
    )

    static let offline: TripFormUiState = {
        var state = create
        state.isOnline = false
        return state
    }()

    static let loading = TripFormUiState(mode: .edit(PreviewSamples.dalat.id), isLoading: true, draft: draft(), isDetailsExpanded: true)

    static let notFound = TripFormUiState(
        mode: .edit(PreviewSamples.dalat.id), isLoading: false, notFound: true, draft: draft(), isDetailsExpanded: true
    )
}
