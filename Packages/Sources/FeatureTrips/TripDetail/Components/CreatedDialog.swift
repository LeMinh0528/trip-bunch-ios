import CoreModelUI
import DesignSystem
import SwiftUI
import TripDomain

/// "Tạo trip thành công!" (SCR-004 FR-11) over the new trip: Chia sẻ → invite sheet, Để sau → close.
struct CreatedDialog: View {
    let trip: Trip
    let onIntent: (TripDetailIntent) -> Void

    var body: some View {
        ZStack {
            AppColor.scrim.ignoresSafeArea().accessibilityHidden(true)
            VStack(spacing: Spacing.md) {
                ZStack(alignment: .bottomTrailing) {
                    TripIconBadge(icon: trip.icon, color: trip.color, size: .large)
                    Image(systemName: Icon.check)
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(Color.white)
                        .frame(width: 22, height: 22)
                        .background(AppColor.positive, in: Circle())
                        .offset(x: 6, y: 6)
                }
                .accessibilityHidden(true)
                Text(tr("trf_created_title")).typeStyle(.title).accessibilityAddTraits(.isHeader)
                Text(tr("trf_created_body")).typeStyle(.body).foregroundStyle(AppColor.onSurfaceMuted)
                    .multilineTextAlignment(.center)
                PrimaryButton(tr("inv_share"), icon: Icon.share) { onIntent(.createdShareTapped) }
                GhostButton(tr("trf_created_later")) { onIntent(.dismissCreatedDialog) }
            }
            .padding(Spacing.xl)
            .background(AppColor.surface, in: RoundedRectangle(cornerRadius: Radius.sheet))
            .padding(Spacing.xl)
            .accessibilityElement(children: .contain)
            .accessibilityAddTraits(.isModal)
        }
    }
}
