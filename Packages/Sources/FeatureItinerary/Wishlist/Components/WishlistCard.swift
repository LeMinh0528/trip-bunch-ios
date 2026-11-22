import CoreModel
import CoreModelUI
import DesignSystem
import ItineraryDomain
import SwiftUI

/// Wishlist item card: category, title, meta, added-by, "Muốn đi · n" + voters.
/// Selection mode: checkbox, teal ring, static vote count. Scheduled items show "Ngày n · 14:00" and are dimmed.
struct WishlistCard: View {
    enum Mode: Equatable {
        case normal(canVote: Bool)
        case selecting(isSelected: Bool)
        case scheduled(TripDay?)
    }

    let place: Place
    let snapshot: ItinerarySnapshot
    let mode: Mode
    let onTap: () -> Void
    let onVote: () -> Void

    var body: some View {
        Button(action: onTap) {
            HStack(alignment: .top, spacing: Spacing.sm) {
                if case .selecting(let isSelected) = mode { CheckboxIndicator(isOn: isSelected).padding(.top, 10) }
                VStack(alignment: .leading, spacing: Spacing.xs) {
                    HStack(alignment: .top, spacing: Spacing.md) {
                        CategoryThumb(place.category)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(place.name).typeStyle(.bodyStrong).foregroundStyle(AppColor.onSurface).lineLimit(2)
                            Text(meta).typeStyle(.caption).foregroundStyle(AppColor.onSurfaceMuted)
                            if let note = place.note { Text(note).typeStyle(.caption).foregroundStyle(AppColor.onSurfaceMuted).lineLimit(2) }
                            if let host = place.url?.host { Text(host).typeStyle(.caption).foregroundStyle(AppColor.primary) }
                        }
                    }
                    footer
                }
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(isSelected ? AppColor.primaryContainer.opacity(0.4) : AppColor.surface, in: RoundedRectangle(cornerRadius: Radius.lg))
            .overlay { if isSelected { RoundedRectangle(cornerRadius: Radius.lg).stroke(AppColor.primary, lineWidth: 1.5) } }
            .panelShadow()
            .opacity(isScheduled ? 0.7 : 1)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityHint(isSelecting ? tr("wsh_select_item_a11y", ["title": place.name]) : "")
    }

    @ViewBuilder private var footer: some View {
        HStack(spacing: Spacing.sm) {
            Text(addedBy).typeStyle(.caption).foregroundStyle(AppColor.onSurfaceMuted)
            Spacer(minLength: 0)
            if place.syncStatus != .synced { SyncBadge(place.syncStatus) }
            switch mode {
            case .normal(let canVote):
                let mine = snapshot.me.map { place.voterIds.contains($0.id) } ?? false
                SmallButton(tr("wsh_vote_button", ["n": String(place.voterIds.count)]),
                            icon: mine ? Icon.heartFilled : Icon.heart, kind: mine ? .primary : .ghost, action: onVote)
                    .disabled(!canVote)
                    .accessibilityAddTraits(mine ? .isSelected : [])
                if !place.voterIds.isEmpty {
                    AvatarStack(place.voterIds.prefix(3).map { (name: snapshot.name(of: $0), seed: $0.rawValue) })
                }
            case .selecting:
                if !place.voterIds.isEmpty {
                    Label(String(place.voterIds.count), systemImage: Icon.heart).typeStyle(.label).foregroundStyle(AppColor.onSurfaceMuted)
                        .accessibilityLabel(tr("wsh_want_count", ["n": String(place.voterIds.count)]))
                }
            case .scheduled(let day):
                if let day { Text(scheduledLabel(day)).typeStyle(.label).foregroundStyle(AppColor.onSurfaceMuted) }
            }
        }
    }

    private var isSelected: Bool { mode == .selecting(isSelected: true) }
    private var isSelecting: Bool { if case .selecting = mode { true } else { false } }
    private var isScheduled: Bool { if case .scheduled = mode { true } else { false } }

    private var meta: String {
        var parts = [place.category.label]
        if let duration = place.durationMinutes { parts.append(ItineraryText.duration(duration)) }
        if let total = snapshot.totalBase(of: place), total > 0 {
            parts.append(ItineraryText.money(total, snapshot.trip.baseCurrency))
        }
        return parts.dropFirst().reduce(parts[0]) { ItineraryText.dot($0, $1) }
    }

    private var addedBy: String {
        tr("wsh_added_by", [
            "name": snapshot.name(of: place.createdBy),
            "time": place.createdAt.formatted(.relative(presentation: .named)),
        ])
    }

    private func scheduledLabel(_ day: TripDay) -> String {
        guard let start = place.startMinute else { return tr("wsh_scheduled_untimed", ["n": String(day.index)]) }
        return tr("wsh_scheduled_at", ["n": String(day.index), "time": DateText.clock(minutes: start)])
    }
}
