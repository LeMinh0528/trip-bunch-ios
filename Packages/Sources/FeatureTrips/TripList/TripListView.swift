import CoreModel
import DesignSystem
import SwiftUI
import TripDomain

/// SCR-003 entry (Home tab root).
struct TripListView: View {
    @StateObject private var viewModel: TripListViewModel
    let navigation: TripsNavigation
    @State private var snackbar: SnackbarMessage?

    init(viewModel: @autoclosure @escaping () -> TripListViewModel, navigation: TripsNavigation) {
        _viewModel = StateObject(wrappedValue: viewModel())
        self.navigation = navigation
    }

    var body: some View {
        TripListScreen(state: viewModel.state, onIntent: viewModel.send)
            .snackbar($snackbar)
            .hidesNavigationBar()
            .task { await viewModel.observeTrips() }
            .task { await viewModel.observeSession() }
            .task {
                for await effect in viewModel.effects.stream() { handle(effect) }
            }
    }

    private func handle(_ effect: TripListUiEffect) {
        switch effect {
        case .navigate(let destination):
            switch destination {
            case .trip(let id): navigation.openTrip(id)
            case .calendar: navigation.openCalendar()
            case .create: navigation.openCreateTrip()
            case .scan: navigation.openJoinScan()
            case .pasteLink: navigation.openJoinLink()
            case .upgrade: navigation.openUpgrade()
            }
        case .unfavorited(let id):
            snackbar = SnackbarMessage(tr("trl_unfavorite_snackbar"), kind: .success, actionTitle: tr("trl_undo")) { [viewModel] in
                viewModel.send(.undoUnfavorite(id))
            }
        case .error(let text):
            snackbar = SnackbarMessage(text, style: .error)
        }
    }
}

struct TripListScreen: View {
    let state: TripListUiState
    let onIntent: (TripListIntent) -> Void

    var body: some View {
        VStack(spacing: 0) {
            BrandHeader(tr("trl_title"), trailing: {
                HeaderActionButton(Icon.calendar, accessibilityLabel: tr("trl_open_calendar")) { onIntent(.openCalendar) }
            }, bottom: {
                BandSegmentedControl(
                    options: [tr("trl_filter_all"), tr("trl_tab_favorites"), tr("trl_tab_archived")],
                    selection: Binding(get: { state.filter.rawValue }, set: { onIntent(.selectFilter(TripListFilter(rawValue: $0) ?? .all)) })
                )
            })
            content
        }
        .rootHeaderBackground()
        .overlay(alignment: .bottomTrailing) {
            if state.showsFab {
                FabMenuOverlay(isOpen: state.isFabMenuOpen, onIntent: onIntent)
            }
        }
    }

    @ViewBuilder private var content: some View {
        if let list = state.list {
            ScreenBody(clearsFab: true, fillsViewport: list.isEmpty(for: state.filter)) {
                if state.isGuest { GuestBanner { onIntent(.guestBannerTapped) } }
                TripListContent(list: list, filter: state.filter, onIntent: onIntent)
            }
            .refreshable { onIntent(.refresh) }
        } else if let error = state.loadError {
            VStack {
                ErrorState(title: tr("trl_err_load_title"), message: error) { onIntent(.retry) }
                Spacer()
            }
            .contentTray()
        } else {
            VStack {
                LoadingState()
                Spacer()
            }
            .contentTray()
        }
    }
}

#Preview("Content") {
    TripListScreen(state: TripListPreviewData.content, onIntent: { _ in })
}

#Preview("Empty · guest") {
    TripListScreen(state: TripListPreviewData.emptyGuest, onIntent: { _ in })
}

#Preview("Favorites") {
    TripListScreen(state: TripListPreviewData.favorites, onIntent: { _ in })
}

#Preview("Archived empty") {
    TripListScreen(state: TripListPreviewData.archivedEmpty, onIntent: { _ in })
}

#Preview("FAB menu open") {
    TripListScreen(state: TripListPreviewData.menuOpen, onIntent: { _ in })
}

#Preview("Loading") {
    TripListScreen(state: TripListUiState(), onIntent: { _ in })
}

#Preview("Error") {
    TripListScreen(state: TripListPreviewData.error, onIntent: { _ in })
}
