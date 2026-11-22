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
                    illustration: Illustration(Icon.planeDeparture, satellites: [Icon.pin, Icon.users]),
                    title: tr("trl_empty"), message: tr("trl_empty_body")
                ) {
                    PrimaryButton(tr("trl_create_trip"), icon: Icon.add) { onIntent(.createTapped) }
                    GhostButton(tr("trl_join_scan"), icon: Icon.scanQr) { onIntent(.scanTapped) }
                }
            } else {
                section(tr("trl_section_ongoing"), list.ongoing)
                section(tr("trl_section_upcoming"), list.upcoming)
                section(tr("trl_section_past"), list.past)
            }
        case .favorites:
            if list.favorites.isEmpty {
                EmptyState(
                    illustration: Illustration(Icon.star, satellites: [Icon.heart, Icon.plane]),
                    title: tr("trl_favorites_empty_title"), message: tr("trl_favorites_empty")
                )
            } else {
                ForEach(list.favorites) { trip in card(trip, line: favoriteLine(trip), archivedTag: trip.isArchived) }
            }
        case .archived:
            if list.archived.isEmpty {
                EmptyState(
                    illustration: Illustration(Icon.archive, satellites: [Icon.check, Icon.calendar]),
                    title: tr("trl_archived_empty_title"), message: tr("trl_archived_empty_body")
                )
            } else {
                ForEach(list.archived) { trip in
                    card(trip, line: tr("trl_archived_on", ["date": trip.archivedAt.map(archivedDate) ?? ""]), archivedTag: false)
                }
            }
        }
    }

    @ViewBuilder
    private func section(_ title: String, _ trips: [Trip]) -> some View {
        if !trips.isEmpty {
            SectionHeader(title)
            ForEach(trips) { trip in card(trip, line: trip.myRole.label, archivedTag: false) }
        }
    }

    private func card(_ trip: Trip, line: String, archivedTag: Bool) -> some View {
        Button { onIntent(.openTrip(trip.id)) } label: {
            TripCard(icon: trip.icon, color: trip.color, title: trip.title, lines: [TripText.datesAndDestination(trip), line]) {
                VStack(alignment: .trailing, spacing: Spacing.xs) {
                    FavoriteButton(isFavorite: trip.isFavorite) { onIntent(.toggleFavorite(trip)) }
                    if archivedTag { Tag(tr("trl_tab_archived"), icon: Icon.archive) }
                }
            }
        }
        .buttonStyle(.plain)
    }

    private func favoriteLine(_ trip: Trip) -> String {
        tr("trl_role_phase", ["role": trip.myRole.label, "phase": TripText.phase(trip)])
    }

    private func archivedDate(_ date: Date) -> String { DateText.full(LocalDate(date, in: .current)) }
}
