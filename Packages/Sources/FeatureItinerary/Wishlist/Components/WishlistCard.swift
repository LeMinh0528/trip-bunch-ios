import CoreModel
import CoreModelUI
import DesignSystem
import ItineraryDomain
import SwiftUI

/// Wishlist item card: category, title, meta, added-by, "Muốn đi · n" + voters.
/// Selection mode: round check, secondary-container fill with a 2pt primary ring, static vote count. Scheduled items show "Ngày n · 14:00" and are dimmed.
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
    /// Avatar row / "+n" → "Ai muốn đi".
    let onVoters: () -> Void

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Radius.card)
        Button(action: onTap) {
            HStack(alignment: .top, spacing: Spacing.md) {
                if case .selecting(let isSelected) = mode { CheckboxIndicator(isOn: isSelected, isRound: true).padding(.top, 2) }
                VStack(alignment: .leading, spacing: Spacing.sm) {
                    HStack(alignment: .top, spacing: Spacing.md) {
                        CategoryThumb(place.category)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(place.name).typeStyle(.titleSmall).foregroundStyle(AppColor.onSurface).lineLimit(2)
                            Text(meta).typeStyle(.bodySmall).foregroundStyle(AppColor.onSurfaceVariant)
                            if let note = place.note { Text(note).typeStyle(.bodySmall).foregroundStyle(AppColor.onSurfaceVariant).lineLimit(2) }
                            if let host = place.url?.host { Text(host).typeStyle(.bodySmall).foregroundStyle(AppColor.primary) }
                        }
                    }
                    footer
                }
            }
            .padding(Spacing.lg)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(isSelected ? AppColor.secondaryContainer : AppColor.card, in: shape)
            .overlay { shape.strokeBorder(isSelected ? AppColor.primary : AppColor.outlineVariant, lineWidth: isSelected ? 2 : 1) }
            .opacity(isScheduled ? 0.7 : 1)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityHint(isSelecting ? tr("wsh_select_item_a11y", ["title": place.name]) : "")
    }

    /// Wireframe 04 SCR-029: added-by line, then "Muốn đi · n" + voters (normal) or added-by ⟷ ♥ n (selecting).
    @ViewBuilder private var footer: some View {
        switch mode {
        case .normal(let canVote):
            addedByLine
            HStack(spacing: Spacing.sm) {
                let mine = snapshot.me.map { place.voterIds.contains($0.id) } ?? false
                SmallButton(tr("wsh_vote_button", ["n": String(place.voterIds.count)]),
                            icon: mine ? Icon.heartFilled : Icon.heart, kind: mine ? .secondary : .ghost, action: onVote)
                    .disabled(!canVote)
                    .accessibilityAddTraits(mine ? .isSelected : [])
                if !place.voterIds.isEmpty {
                    Button(action: onVoters) {
                        AvatarStack(place.voterIds.map { (name: snapshot.name(of: $0), seed: $0.rawValue) })
                            .frame(minHeight: TouchTarget.minimum)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(tr("wsh_voters_title"))
                }
                Spacer(minLength: 0)
                if place.syncStatus != .synced { SyncBadge(place.syncStatus) }
            }
        case .selecting:
            HStack(spacing: Spacing.sm) {
                addedByLine
                Spacer(minLength: 0)
                if !place.voterIds.isEmpty {
                    Label(String(place.voterIds.count), systemImage: Icon.heartFilled)
                        .typeStyle(.labelMedium)
                        .foregroundStyle(AppColor.onPrimaryContainer)  // `.votes`: brand-d
                        .accessibilityLabel(tr("wsh_want_count", ["n": String(place.voterIds.count)]))
                }
            }
        case .scheduled(let day):
            HStack(spacing: Spacing.sm) {
                addedByLine
                Spacer(minLength: 0)
                if place.syncStatus != .synced { SyncBadge(place.syncStatus) }
                if let day { Text(scheduledLabel(day)).typeStyle(.labelLarge).foregroundStyle(AppColor.onSurfaceVariant) }
            }
        }
    }

    private var addedByLine: some View {
        Text(addedBy).typeStyle(.bodySmall).foregroundStyle(AppColor.onSurfaceVariant).lineLimit(1)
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
        return ItineraryText.dotted(parts)
    }

    private var addedBy: String {
        tr("wsh_added_by", [
            "name": snapshot.name(of: place.createdBy),
            "relative_time": place.createdAt.formatted(.relative(presentation: .named)),
        ])
    }

    private func scheduledLabel(_ day: TripDay) -> String {
        guard let start = place.startMinute else { return tr("wsh_scheduled_untimed", ["n": String(day.index)]) }
        return tr("wsh_scheduled_at", ["n": String(day.index), "time": DateText.clock(minutes: start)])
    }
}

#Preview("Wishlist cards") {
    let snapshot = PreviewData.snapshot()
    ScrollView {
        VStack(spacing: Spacing.sm) {
            WishlistCard(place: PreviewData.places[11], snapshot: snapshot, mode: .normal(canVote: true), onTap: {}, onVote: {}, onVoters: {})
            WishlistCard(place: PreviewData.places[11], snapshot: snapshot, mode: .selecting(isSelected: true), onTap: {}, onVote: {}, onVoters: {})
            WishlistCard(place: PreviewData.places[1], snapshot: snapshot, mode: .scheduled(PreviewData.days[1]), onTap: {}, onVote: {}, onVoters: {})
        }
        .padding()
    }
    .background(AppColor.contentTray)
}
