import DesignSystem
import Foundation
import TripDomain

enum TripListPreviewData {
    static let list = ObserveTripListUseCase.group(PreviewSamples.all, now: Date())
    static let emptyList = ObserveTripListUseCase.group([], now: Date())

    static let content = TripListUiState(isLoading: false, list: list)
    static let emptyGuest = TripListUiState(isLoading: false, list: emptyList, isGuest: true)
    static let favorites = TripListUiState(isLoading: false, filter: .favorites, list: list)
    static let archivedEmpty = TripListUiState(
        isLoading: false, filter: .archived, list: ObserveTripListUseCase.group([PreviewSamples.dalat], now: Date())
    )
    static let menuOpen = TripListUiState(isLoading: false, list: list, isFabMenuOpen: true)
    static let error = TripListUiState(isLoading: false, loadError: tr("err_load_offline_body"))
}
