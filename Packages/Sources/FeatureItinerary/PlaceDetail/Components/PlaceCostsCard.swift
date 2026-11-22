import CoreModel
import CoreModelUI
import DesignSystem
import ItineraryDomain
import SwiftUI

/// "Chi phí dự kiến": total in base (≈ when a rate is missing), each line with type, per-person "= x cho n người";
/// Wishlist items carry the reference-only hint (FR-MAP-20/21).
struct PlaceCostsCard: View {
    let place: Place
    let totalBase: Int64?
    let baseCurrency: CurrencyCode
    let memberCount: Int

    var body: some View {
        Card {
            HStack {
                Text(tr("psr_field_cost")).typeStyle(.bodyStrong)
                Spacer()
                if let totalBase {
                    MoneyText(Money(totalBase, baseCurrency), style: .bodyStrong)
                } else {
                    Tag(tr("iti_budget_missing_fx", ["currencies": missingCurrencies]), style: .warning)
                }
            }
            ForEach(Array(place.estimatedCosts.enumerated()), id: \.offset) { _, cost in
                line(cost)
            }
            if place.isWishlist {
                HelpText(tr("plc_cost_wishlist_hint"))
            }
        }
        .accessibilityElement(children: .combine)
    }

    private func line(_ cost: EstimatedCost) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(alignment: .firstTextBaseline) {
                Text(cost.label ?? place.name).typeStyle(.body).foregroundStyle(AppColor.onSurface)
                Spacer(minLength: Spacing.sm)
                MoneyText(cost.amount, style: .body)
            }
            Text(tr(cost.type == .total ? "plc_cost_type_total" : "plc_cost_type_per_person"))
                .typeStyle(.caption).foregroundStyle(AppColor.onSurfaceMuted)
            if cost.type == .perPerson {
                Text(tr("plc_cost_line_per_person_total", [
                    "amount": MoneyFormat.string(BudgetCalculator.lineTotal(cost, activeMembers: memberCount)),
                    "n": String(memberCount),
                ]))
                .typeStyle(.caption).foregroundStyle(AppColor.onSurfaceMuted)
            }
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
    .background(AppColor.background)
}
