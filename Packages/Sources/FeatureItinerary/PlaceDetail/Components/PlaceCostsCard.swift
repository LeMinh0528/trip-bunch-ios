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
    let totalBase: Int64?
    let baseCurrency: CurrencyCode
    let memberCount: Int

    var body: some View {
        // wireframe `.card.costs`: header row "Chi phí dự kiến · total", lines 6pt padding divided by 1pt lines,
        // amounts in Body Small, then "Cả nhóm …".
        Card {
            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .firstTextBaseline) {
                    Text(tr("psr_field_cost")).typeStyle(.titleSmall).foregroundStyle(AppColor.onSurface)
                    Spacer(minLength: Spacing.sm)
                    if totalBase == nil {
                        Tag(tr("iti_budget_missing_fx", ["currencies": missingCurrencies]), style: .warning)
                    } else if let perPerson {
                        Text(tr("plc_cost_per_person_unit", ["amount": MoneyFormat.string(perPerson)]))
                            .typeStyle(.titleSmall).foregroundStyle(AppColor.onSurface).lineLimit(1)
                    }
                }
                .padding(.bottom, 6)
                ForEach(Array(place.estimatedCosts.enumerated()), id: \.offset) { _, cost in
                    RowDivider()
                    line(cost).padding(.vertical, 6)
                }
                if let totalBase {
                    Text(tr("plc_cost_group_total", [
                        "amount": MoneyFormat.string(Money(totalBase, baseCurrency)), "n": String(memberCount),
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

    /// Sum shown on the header row when every line is per person in one currency ("75.000đ / người").
    private var perPerson: Money? {
        let costs = place.estimatedCosts
        guard let currency = costs.first?.amount.currency,
              costs.allSatisfy({ $0.type == .perPerson && $0.amount.currency == currency }) else { return nil }
        return Money(costs.reduce(0) { $0 + $1.amount.amount }, currency)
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

    private var missingCurrencies: String {
        Set(place.estimatedCosts.map(\.amount.currency)).filter { $0 != baseCurrency }.map(\.rawValue).sorted()
            .joined(separator: ", ")
    }
}

#Preview("Costs") {
    VStack {
        PlaceCostsCard(place: PreviewData.places[1], totalBase: 300_000, baseCurrency: .vnd, memberCount: 4)
        PlaceCostsCard(place: PreviewData.places[11], totalBase: nil, baseCurrency: .vnd, memberCount: 3)
    }
    .padding()
    .background(AppColor.contentTray)
}
