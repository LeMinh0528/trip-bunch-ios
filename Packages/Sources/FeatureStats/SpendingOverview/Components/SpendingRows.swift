import CoreModel
import CoreModelUI
import DesignSystem
import ExpenseDomain
import SwiftUI

/// "Theo danh mục" row: category thumb (identity hue), label, "amount · n%", meter.
struct CategoryShareRow: View {
    let share: SpendingOverview.CategoryShare
    let total: Int64

    var body: some View {
        HStack(spacing: Spacing.md) {
            CategoryThumb(share.category)
            VStack(alignment: .leading, spacing: Spacing.xs) {
                HStack {
                    Text(share.category.label).typeStyle(.bodyMedium).foregroundStyle(AppColor.onSurface)
                    Spacer()
                    Text(tr("spo_percent", [
                        "amount": MoneyFormat.string(Money(share.myShare, share.currency)), "percent": String(percent),
                    ]))
                    .typeStyle(.bodySmall).foregroundStyle(AppColor.onSurfaceVariant)
                }
                Meter(numerator: share.myShare, denominator: total)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private var percent: Int64 { total > 0 ? share.myShare * 100 / total : 0 }
}

/// "Theo chuyến đi" card (wireframe 02, 2026-11-27, `component.tripStat` card*): 48 trip icon, name 17/22 + dates
/// under it (week adds "· n ngày trong tuần"), star top-right; a divider; then two equal columns: wallet + Đã thanh
/// toán (on-surface), scale + Phần phải chịu (primary). VoiceOver reads the full labels.
struct TripSpendingCard: View {
    let trip: SpendingOverview.TripRow
    let showsDaysInPeriod: Bool
    let action: () -> Void

    private typealias C = Tokens.Component.TripStat

    var body: some View {
        Button(action: action) {
            Card(padding: 14) {
                VStack(alignment: .leading, spacing: 0) {
                    HStack(spacing: 14) {
                        TripIconBadge(icon: trip.icon, color: trip.color, size: .hero)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(trip.title)
                                .typeFace(.titleCard, size: C.cardNameSize, lineHeight: C.cardNameLine)
                                .foregroundStyle(AppColor.onSurface)
                                .lineLimit(1)
                            if let dates {
                                Text(dates).typeStyle(.bodyMedium).foregroundStyle(AppColor.onSurfaceVariant).lineLimit(1)
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        Image(systemName: trip.isFavorite ? Icon.starFilled : Icon.star)
                            .font(.system(size: ComponentSize.iconSmall))
                            .foregroundStyle(trip.isFavorite ? AppColor.favorite : AppColor.onSurfaceVariant)
                            .frame(maxHeight: .infinity, alignment: .top)
                            .accessibilityLabel(trip.isFavorite ? tr("trl_tab_favorites") : "")
                            .accessibilityHidden(!trip.isFavorite)
                    }
                    .fixedSize(horizontal: false, vertical: true)
                    RowDivider()
                        .padding(.top, C.cardDividerGap)
                        .padding(.bottom, Spacing.md)
                    HStack(spacing: Spacing.sm) {
                        figure(Icon.wallet, tr("spo_my_paid"), trip.myPaid, AppColor.onSurface)
                        figure(Icon.scale, tr("spo_my_share"), trip.myShare, AppColor.primary)
                    }
                }
                .padding(.bottom, -2)   // 14 sides / top, 12 bottom
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
    }

    private var dates: String? {
        guard let range = DateText.range(trip.startDate, trip.endDate) else { return nil }
        guard showsDaysInPeriod else { return range }
        return tr("common_dot_join", ["a": range, "b": tr("spo_days_in_period", ["n": String(trip.daysInPeriod)])])
    }

    /// Half-width column: 20pt icon + bold 18/24 amount in `tint`; VoiceOver: "Đã thanh toán 1.450.000đ".
    private func figure(_ icon: String, _ label: String, _ amount: Int64, _ tint: Color) -> some View {
        let text = MoneyFormat.string(Money(amount, trip.baseCurrency))
        return HStack(spacing: Spacing.sm) {
            Image(systemName: icon).font(.system(size: C.cardFigureIcon))
            Text(text).typeFace(.figureMedium, size: C.cardFigureSize, lineHeight: C.cardFigureLine).lineLimit(1).minimumScaleFactor(0.8)
        }
        .foregroundStyle(tint)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(tr("common_dot_join", ["a": label, "b": text]))
    }
}

#Preview {
    VStack {
        Card {
            CategoryShareRow(share: StatsPreviewData.month.byCategory[0], total: 2_900_000)
        }
        TripSpendingCard(trip: StatsPreviewData.month.trips[0], showsDaysInPeriod: false) {}
        TripSpendingCard(trip: StatsPreviewData.month.trips[1], showsDaysInPeriod: true) {}
    }
    .padding()
    .background(AppColor.contentTray)
}
