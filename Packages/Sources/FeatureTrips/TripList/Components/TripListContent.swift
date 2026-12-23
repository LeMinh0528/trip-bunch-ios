import CoreModel
import CoreModelUI
import DesignSystem
import SwiftUI
import TripDomain

/// Home list (hướng B): Yêu thích pinned on top, then Đang diễn ra / Sắp tới / Đã kết thúc without those favourites,
/// then the Đã lưu trữ row; or the empty state (plus the row when only archived trips exist).
struct TripListContent: View {
    let list: TripList
    let onIntent: (TripListIntent) -> Void

    /// Empty list (wireframe 02 `.empty.wide`, `component.emptyTrips`): wide scene as wide as the column, title
    /// Title Large bold, body, then two full-width 48pt pills, create and join by QR.
    private func tabEmpty(_ asset: Illustration.Asset, title: String, body: String,
                          @ViewBuilder actions: () -> some View = { EmptyView() }) -> some View {
        typealias E = Tokens.Component.EmptyTrips
        return VStack(spacing: E.gap) {
            Illustration(asset).padding(.bottom, E.illustrationGap)
            Text(title)
                .typeFace(.headlineSmall, size: 22, lineHeight: 28, tracking: -0.22)  // titleLarge size, bold face
                .foregroundStyle(AppColor.onSurface)
                .multilineTextAlignment(.center)
                .accessibilityAddTraits(.isHeader)
            Text(body)
                .typeStyle(.bodyMedium)
                .foregroundStyle(AppColor.onSurfaceVariant)
                .multilineTextAlignment(.center)
                .padding(.bottom, E.bodyBottom)
            actions()
        }
        .padding(.vertical, Spacing.xl)
        .frame(maxWidth: .infinity)
        .centeredInTray()
    }

    var body: some View {
        if !list.hasActiveTrip {
            tabEmpty(.emptyTripsScene, title: tr("trl_empty"), body: tr("trl_empty_body")) {
                VStack(spacing: Tokens.Component.EmptyTrips.buttonGap) {
                    PrimaryButton(tr("trl_create_trip"), icon: Icon.add) { onIntent(.createTapped) }
                    GhostButton(tr("trl_join_scan"), icon: Icon.scanQr) { onIntent(.scanTapped) }
                }
                .environment(\.buttonSize, .large)
            }
        } else {
            // Favourites mix phases: the name carries the trip's phase chip.
            if !list.pinned.isEmpty {
                SectionHeader(tr("trl_section_favorites"))
                ForEach(list.pinned) { trip in
                    card(trip, status: TripText.phaseChip(trip), meta: [TripText.datesMeta(trip), [TripText.roleMeta(trip.myRole)]])
                }
            }
            section(tr("trl_section_ongoing"), list.unpinned(list.ongoing), isOngoing: true)
            section(tr("trl_section_upcoming"), list.unpinned(list.upcoming))
            section(tr("trl_section_past"), list.unpinned(list.past))
        }
        if !list.archived.isEmpty { archiveRow(count: list.archived.count) }
    }

    /// Last item (`component.archiveRow`): suitcase art, "Đã lưu trữ" over "n chuyến · chỉ xem", chevron; one button
    /// to the archive screen.
    private func archiveRow(count: Int) -> some View {
        typealias R = Tokens.Component.ArchiveRow
        let title = tr("trl_tab_archived"), subtitle = tr("trl_archive_row_sub", ["n": String(count)])
        let shape = RoundedRectangle(cornerRadius: R.radius, style: .continuous)
        return Button { onIntent(.openArchive) } label: {
            HStack(spacing: R.gap) {
                Illustration(.emptyArchiveScene).frame(width: R.artWidth, height: R.artHeight)
                VStack(alignment: .leading, spacing: 0) {
                    Text(title).typeFace(.labelLarge, size: 15, lineHeight: 20).foregroundStyle(AppColor.onSurface)
                    Text(subtitle).typeStyle(.bodySmall).foregroundStyle(AppColor.onSurfaceVariant)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: Icon.chevronRight)
                    .font(.system(size: R.chevron * 0.75))
                    .foregroundStyle(AppColor.onSurfaceVariant)
                    .frame(width: R.chevron, height: R.chevron)
            }
            .padding(.leading, R.paddingStart)
            .padding(.trailing, R.paddingEnd)
            .padding(.vertical, R.paddingY)
            .frame(minHeight: R.minHeight)
            .background(AppColor.guestBanner, in: shape)  // same card as the guest banner: white, dark surface-container-low
            .overlay(shape.strokeBorder(AppColor.outlineVariant, lineWidth: 1))
            .contentShape(shape)
        }
        .buttonStyle(.plain)
        .padding(.top, R.marginTop)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(title), \(subtitle)")
        .accessibilityAddTraits(.isButton)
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

    private func card(_ trip: Trip, status: TripStatusChip? = nil, meta: [[IconMetaLine.Item]], isOngoing: Bool = false) -> some View {
        TripListCard(trip: trip, status: status, meta: meta, isOngoing: isOngoing,
                     onOpen: { onIntent(.openTrip(trip.id)) }, onToggleFavorite: { onIntent(.toggleFavorite(trip)) })
    }
}

/// Trip card of the Home list and the archive: tap → trip detail, the star toggles the favourite.
struct TripListCard: View {
    let trip: Trip
    var status: TripStatusChip?
    let meta: [[IconMetaLine.Item]]
    var isOngoing = false
    let onOpen: () -> Void
    let onToggleFavorite: () -> Void

    var body: some View {
        Button(action: onOpen) {
            TripCard(
                icon: trip.icon, color: trip.color, title: trip.title, status: status, meta: meta,
                people: trip.memberPreview.map { ($0.displayName, $0.id.rawValue) }, memberCount: trip.memberCount,
                placeholders: Set(trip.memberPreview.filter(\.isPlaceholder).map(\.id.rawValue)),
                dayChip: isOngoing ? TripText.dayProgress(trip) : nil
            ) {
                FavoriteButton(isFavorite: trip.isFavorite, action: onToggleFavorite)
            }
        }
        .buttonStyle(.plain)
    }
}

extension TripList {
    /// A non-archived trip on the list (the empty state shows otherwise).
    var hasActiveTrip: Bool { !ongoing.isEmpty || !upcoming.isEmpty || !past.isEmpty }
    /// Yêu thích: non-archived favourites, newest favourite first.
    var pinned: [Trip] { favorites.filter { !$0.isArchived } }
    /// A phase section without the trips already pinned in Yêu thích.
    func unpinned(_ trips: [Trip]) -> [Trip] { trips.filter { !$0.isFavorite } }
}

private extension View {
    /// Takes the tray height left under the guest banner and centres the empty state in it.
    func centeredInTray() -> some View { frame(maxWidth: .infinity, maxHeight: .infinity) }
}
