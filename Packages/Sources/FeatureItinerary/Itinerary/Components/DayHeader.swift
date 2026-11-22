import CoreModel
import CoreModelUI
import DesignSystem
import ItineraryDomain
import SwiftUI

/// Day title + "{n} điểm · {h} đã xếp" + note, budget chip (→ "Khoản dự kiến"), "+ Thêm địa điểm" (Owner).
struct DayHeader: View {
    let plan: ItineraryOverview.DayPlan
    let currency: CurrencyCode
    let canEdit: Bool
    let onIntent: (ItineraryIntent) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(ItineraryText.dayTitle(plan.day)).typeStyle(.titleHero).accessibilityAddTraits(.isHeader)
                    Text(tr("iti_day_summary", [
                        "n": String(plan.timeline.placeCount),
                        "scheduled": ItineraryText.duration(plan.timeline.scheduledMinutes),
                    ]))
                    .typeStyle(.caption).foregroundStyle(AppColor.onSurfaceMuted)
                }
                Spacer(minLength: Spacing.sm)
                budgetChip
            }
            if let note = plan.day.note, !note.isEmpty {
                Text(note).typeStyle(.caption).foregroundStyle(AppColor.onSurfaceMuted)
            }
            if canEdit {
                SmallButton(tr("iti_add_place")) { onIntent(.addItem) }
            }
        }
        .padding(.top, Spacing.sm)
    }

    private var budgetChip: some View {
        let amount = MoneyFormat.string(Money(plan.budgetBase, currency))
        return Button { onIntent(.openDayBudget) } label: {
            HStack(spacing: 2) {
                Text(amount).typeStyle(.label)
                Image(systemName: Icon.chevronRight).imageScale(.small)
            }
            .padding(.horizontal, Spacing.md)
            .frame(minHeight: 32)
            .foregroundStyle(AppColor.onPrimaryContainer)
            .background(AppColor.primaryContainer, in: Capsule())
            .frame(minHeight: TouchTarget.minimum)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(tr("iti_day_budget_a11y", ["amount": amount]))
    }
}
