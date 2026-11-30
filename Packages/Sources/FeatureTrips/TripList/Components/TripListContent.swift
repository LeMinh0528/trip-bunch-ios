import CoreModel
import CoreModelUI
import DesignSystem
import SwiftUI
import TripDomain

/// Body of the selected tab: sections (Tất cả), flat favourites, flat archive, or the tab's empty state.
struct TripListContent: View {
    let list: TripList
    let filter: TripListFilter
    let onIntent: (TripListIntent) -> Void

    var body: some View {
        switch filter {
        case .all:
            if !list.hasAnyTrip {
                EmptyState(
                    illustration: Illustration(.emptyTrips),
                    title: tr("trl_empty"), message: tr("trl_empty_body")
                ) {
                    PrimaryButton(tr("trl_create_trip"), icon: Icon.add) { onIntent(.createTapped) }
                    GhostButton(tr("trl_join_scan"), icon: Icon.scanQr) { onIntent(.scanTapped) }
                }
                .centeredInTray()
            } else {
                section(tr("trl_section_ongoing"), list.ongoing, isOngoing: true)
                section(tr("trl_section_upcoming"), list.upcoming)
                section(tr("trl_section_past"), list.past)
            }
        case .favorites:
            if list.favorites.isEmpty {
                EmptyState(
                    illustration: Illustration(.emptyFavorites),
                    title: tr("trl_favorites_empty_title"), message: tr("trl_favorites_empty")
                )
                .centeredInTray()
            } else {
                // Favourites mix phases: the name carries a small status tag (archived wins).
                ForEach(list.favorites) { trip in
                    card(trip, statusTag: trip.isArchived ? tr("trl_tab_archived") : TripText.phase(trip),
                         meta: [TripText.datesMeta(trip), [TripText.roleMeta(trip.myRole)]])
                }
            }
        case .archived:
            if list.archived.isEmpty {
                EmptyState(
                    illustration: Illustration(.emptyArchive),
                    title: tr("trl_archived_empty_title"), message: tr("trl_archived_empty_body")
                )
                .centeredInTray()
            } else {
                // Archive date: box icon + date only (no "Lưu trữ" word), read as trl_archived_on_a11y.
                ForEach(list.archived) { trip in
                    let date = trip.archivedAt.map(archivedDate) ?? ""
                    card(trip, meta: [TripText.datesMeta(trip), [IconMetaLine.Item(icon: Icon.archive, text: date)]])
                        .accessibilityHint(tr("trl_archived_on_a11y", ["date": date]))
                }
            }
        }
    }

    @ViewBuilder
    private func section(_ title: String, _ trips: [Trip], isOngoing: Bool = false) -> some View {
        if !trips.isEmpty {
            SectionHeader(title)
            ForEach(trips) { trip in
                card(trip, meta: [TripText.datesMeta(trip), [TripText.roleMeta(trip.myRole)]], isOngoing: isOngoing)
            }
        }
    }

    private func card(_ trip: Trip, statusTag: String? = nil, meta: [[IconMetaLine.Item]], isOngoing: Bool = false) -> some View {
        Button { onIntent(.openTrip(trip.id)) } label: {
            TripCard(
                icon: trip.icon, color: trip.color, title: trip.title, statusTag: statusTag, meta: meta,
                people: trip.memberPreview.map { ($0.displayName, $0.id.rawValue) }, memberCount: trip.memberCount,
                placeholders: Set(trip.memberPreview.filter(\.isPlaceholder).map(\.id.rawValue)),
                isOngoing: isOngoing, dayChip: isOngoing ? TripText.dayProgress(trip) : nil
            ) {
                FavoriteButton(isFavorite: trip.isFavorite) { onIntent(.toggleFavorite(trip)) }
            }
        }
        .buttonStyle(.plain)
    }

    private func archivedDate(_ date: Date) -> String { DateText.full(LocalDate(date, in: .current)) }
}

extension TripList {
    /// The selected tab shows its empty state (ScreenBody then fills the tray so it can centre).
    func isEmpty(for filter: TripListFilter) -> Bool {
        switch filter {
        case .all: return !hasAnyTrip
        case .favorites: return favorites.isEmpty
        case .archived: return archived.isEmpty
        }
    }
}

private extension View {
    /// Takes the tray height left under the guest banner and centres the empty state in it.
    func centeredInTray() -> some View { frame(maxWidth: .infinity, maxHeight: .infinity) }
}
