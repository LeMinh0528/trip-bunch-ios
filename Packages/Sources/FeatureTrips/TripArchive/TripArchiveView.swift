import CoreModel
import CoreModelUI
import DesignSystem
import SwiftUI
import TripDomain

/// SCR-003a Đã lưu trữ (pushed from the archive row of Home).
struct TripArchiveView: View {
    @StateObject private var viewModel: TripArchiveViewModel
    let navigation: TripsNavigation
    @State private var snackbar: SnackbarMessage?

    init(viewModel: @autoclosure @escaping () -> TripArchiveViewModel, navigation: TripsNavigation) {
        _viewModel = StateObject(wrappedValue: viewModel())
        self.navigation = navigation
    }

    var body: some View {
        TripArchiveScreen(state: viewModel.state, onIntent: viewModel.send)
            .snackbar($snackbar)
            .task { await viewModel.observe() }
            .task {
                for await effect in viewModel.effects.stream() {
                    switch effect {
                    case .openTrip(let id): navigation.openTrip(id)
                    case .close: navigation.close()
                    case .error(let text): snackbar = SnackbarMessage(text, style: .error)
                    }
                }
            }
    }
}

struct TripArchiveScreen: View {
    private typealias S = Tokens.Component.ArchiveScreen
    let state: TripArchiveUiState
    let onIntent: (TripArchiveIntent) -> Void

    var body: some View {
        Group {
            if state.isLoading {
                LoadingState().frame(maxHeight: .infinity).contentTray()
            } else {
                ScreenBody {
                    hero
                    ForEach(state.years) { group in
                        SectionHeader(tr("arc_year", ["year": String(group.year)]))
                        ForEach(group.trips) { trip in card(trip) }
                    }
                }
            }
        }
        .skyTopBar(tr("arc_title"))
    }

    /// Count + hint, suitcase art on the right; carries the sky-to-surface fade of the first `skyHeight` of the content.
    private var hero: some View {
        HStack(spacing: S.heroGap) {
            VStack(alignment: .leading, spacing: Spacing.xs) {
                Text(tr("arc_count", ["n": String(state.trips.count)]))
                    .typeFace(.headlineSmall, size: 22, lineHeight: 28, tracking: -0.22)  // 22/28 700 −0.01em
                    .foregroundStyle(AppColor.onSurface)
                Text(tr("arc_hint"))
                    .typeStyle(.bodySmall)
                    .foregroundStyle(AppColor.onSurfaceVariant)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Illustration(.emptyArchiveScene).frame(width: S.heroArtWidth)
        }
        .background(alignment: .top) {
            // Reaches the scroll content's edges: out of the 16 side gutters and up over the 16 top gutter.
            LinearGradient(colors: [AppColor.rootHeaderSky, AppColor.surface], startPoint: .top, endPoint: .bottom)
                .frame(height: S.skyHeight)
                .padding(.horizontal, -Spacing.lg)
                .offset(y: -Spacing.lg)
                .accessibilityHidden(true)
        }
    }

    /// Archive date instead of the role: box icon + date only, read as trl_archived_on_a11y.
    private func card(_ trip: Trip) -> some View {
        let date = trip.archivedAt.map { DateText.full(LocalDate($0, in: .current)) } ?? ""
        return TripListCard(
            trip: trip, meta: [TripText.datesMeta(trip), [IconMetaLine.Item(icon: Icon.archive, text: date)]],
            onOpen: { onIntent(.openTrip(trip.id)) }, onToggleFavorite: { onIntent(.toggleFavorite(trip)) }
        )
        .accessibilityHint(tr("trl_archived_on_a11y", ["date": date]))
    }
}

#Preview("Content") {
    NavigationStack {
        TripArchiveScreen(
            state: TripArchiveUiState(isLoading: false, trips: [PreviewSamples.sapa, PreviewSamples.trip(
                "vt", "Vũng Tàu", icon: .beach, color: .pink, start: -400, end: -398, status: .settled, archived: true
            )]),
            onIntent: { _ in }
        )
    }
}

#Preview("Loading") {
    NavigationStack { TripArchiveScreen(state: TripArchiveUiState(), onIntent: { _ in }) }
}
