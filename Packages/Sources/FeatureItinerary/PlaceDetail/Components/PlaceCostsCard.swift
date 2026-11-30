import CoreModel
import CoreModelUI
import DesignSystem
import ItineraryDomain
import SwiftUI

/// "Chi phí dự kiến" (wireframe 04 SCR-006): one row per line ("30.000đ / người" for per-person lines), then
/// "Cả nhóm {total} · {n} người" in base (warning tag when a rate is missing). Wishlist items carry the
/// reference-only hint (FR-MAP-20/21).
struct PlaceCostsCard: View {
    let place: Place
    let summary: PlaceCostSummary

    var body: some View {
        // wireframe `.card.costs`: header row "Chi phí dự kiến · total", lines 6pt padding divided by 1pt lines,
        // amounts in Body Small, then "Cả nhóm …".
        Card {
            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .firstTextBaseline) {
                    Text(tr("psr_field_cost")).typeStyle(.titleSmall).foregroundStyle(AppColor.onSurface)
                    Spacer(minLength: Spacing.sm)
                    if summary.totalBase == nil {
                        Tag(tr("iti_budget_missing_fx", [
                            "currencies": summary.missingFxCurrencies.map(\.rawValue).joined(separator: ", "),
                        ]), style: .warning)
                    } else if let perPerson = summary.perPerson {
                        Text(tr("plc_cost_per_person_unit", ["amount": MoneyFormat.string(perPerson)]))
                            .typeStyle(.titleSmall).foregroundStyle(AppColor.onSurface).lineLimit(1)
                    }
                }
                .padding(.bottom, 6)
                ForEach(Array(place.estimatedCosts.enumerated()), id: \.offset) { _, cost in
                    RowDivider()
                    line(cost).padding(.vertical, 6)
                }
                if let totalBase = summary.totalBase {
                    Text(tr("plc_cost_group_total", [
                        "amount": MoneyFormat.string(Money(totalBase, summary.baseCurrency)), "n": String(summary.memberCount),
                    ]))
                    .typeStyle(.bodySmall).foregroundStyle(AppColor.onSurfaceVariant)
                    .padding(.top, 2)
                }
            }
            if place.isWishlist {
                HelpText(tr("plc_cost_wishlist_hint"))
            }
        }
        .accessibilityElement(children: .combine)
    }

    private func line(_ cost: EstimatedCost) -> some View {
        let amount = MoneyFormat.string(cost.amount)
        return HStack(alignment: .firstTextBaseline) {
            Text(cost.label ?? place.name).typeStyle(.bodyMedium).foregroundStyle(AppColor.onSurface)
            Spacer(minLength: Spacing.sm)
            Text(cost.type == .perPerson ? tr("plc_cost_per_person_unit", ["amount": amount]) : amount)
                .typeStyle(.bodySmall).monospacedDigit().foregroundStyle(AppColor.onSurfaceVariant)
                .lineLimit(1)
        }
    }
}

#Preview("Costs") {
    VStack {
        PlaceCostsCard(place: PreviewData.places[1], summary: BudgetCalculator.costSummary(
            PreviewData.places[1], base: .vnd, rates: [], activeMembers: 4
        ))
        PlaceCostsCard(place: PreviewData.places[11], summary: BudgetCalculator.costSummary(
            PreviewData.places[11], base: .vnd, rates: [], activeMembers: 3
        ))
    }
    .padding()
    .background(AppColor.contentTray)
}
