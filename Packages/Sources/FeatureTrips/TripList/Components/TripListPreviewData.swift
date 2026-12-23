import DesignSystem
import Foundation
import TripDomain

enum TripListPreviewData {
    static let list = ObserveTripListUseCase.group(PreviewSamples.all, now: Date())
    static let emptyList = ObserveTripListUseCase.group([], now: Date())

    static let content = TripListUiState(isLoading: false, list: list)
    static let emptyGuest = TripListUiState(isLoading: false, list: emptyList, isGuest: true)
    static let archivedOnly = TripListUiState(
        isLoading: false, list: ObserveTripListUseCase.group([PreviewSamples.sapa], now: Date())
    )
    static let menuOpen = TripListUiState(isLoading: false, list: list, isFabMenuOpen: true)
    static let error = TripListUiState(isLoading: false, loadError: tr("err_load_offline_body"))
}
