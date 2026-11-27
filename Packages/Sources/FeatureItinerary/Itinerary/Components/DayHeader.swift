import CoreModel
import CoreModelUI
import DesignSystem
import ItineraryDomain
import SwiftUI

/// Day title + "{n} điểm · {h} đã xếp" + note, budget chip (→ "Khoản dự kiến"). Adding a place is the FAB.
struct DayHeader: View {
    let plan: ItineraryOverview.DayPlan
    let currency: CurrencyCode
    let canEdit: Bool
    let onIntent: (ItineraryIntent) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            HStack(alignment: .center) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(ItineraryText.dayTitle(plan.day)).typeStyle(.titleMedium).foregroundStyle(AppColor.onSurface)
                        .accessibilityAddTraits(.isHeader)
                    Text(tr("iti_day_summary", [
                        "n": String(plan.timeline.placeCount),
                        "scheduled": ItineraryText.duration(plan.timeline.scheduledMinutes),
                    ]))
                    .typeStyle(.bodySmall).foregroundStyle(AppColor.onSurfaceVariant)
                }
                Spacer(minLength: Spacing.sm)
                budgetChip
            }
            if let note = plan.day.note, !note.isEmpty {
                Text(note).typeStyle(.bodySmall).foregroundStyle(AppColor.onSurfaceVariant)
            }
        }
        .padding(.top, Spacing.sm)
    }

    private var budgetChip: some View {
        let amount = MoneyFormat.string(Money(plan.budgetBase, currency))
        return Button { onIntent(.openDayBudget) } label: {
            HStack(spacing: 2) {
                Text(amount).typeStyle(.labelLarge)
                Image(systemName: Icon.chevronRight).font(.system(size: ComponentSize.iconMeta))
            }
            .padding(.leading, Spacing.md)
            .padding(.trailing, Spacing.sm)
            .frame(minHeight: ComponentSize.chip)
            .foregroundStyle(AppColor.onSecondaryContainer)
            .background(AppColor.secondaryContainer, in: RoundedRectangle(cornerRadius: Radius.sm))
            .frame(minHeight: TouchTarget.minimum)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(tr("iti_day_budget_a11y", ["amount": amount]))
    }
}
