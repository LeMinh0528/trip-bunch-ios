import DesignSystem
import SwiftUI
import TripDomain
import UIKit

/// "Link tham gia" block (SCR-015 §1.1): small QR, link, copy and share. Works offline with the cached link.
struct JoinLinkCard: View {
    let trip: Trip
    let onShowQr: () -> Void
    let onShare: () -> Void
    let onCopied: () -> Void

    var body: some View {
        Card {
            Text(tr("mem_join_link")).typeStyle(.bodyStrong)
            if trip.isArchived {
                OfflineNote(tr("inv_archived"))
            } else if let url = trip.joinURL {
                HStack(spacing: Spacing.md) {
                    Button(action: onShowQr) {
                        QrCodeImage(url: url).frame(width: 64, height: 64)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(tr("inv_show_qr"))
                    VStack(alignment: .leading, spacing: 2) {
                        Text(tr("inv_link_hint")).typeStyle(.caption).foregroundStyle(AppColor.onSurfaceMuted)
                        Text(url.absoluteString).typeStyle(.caption).lineLimit(1).truncationMode(.head)
                    }
                }
                HStack(spacing: Spacing.sm) {
                    SmallButton(tr("inv_copy"), icon: Icon.copy) {
                        UIPasteboard.general.url = url
                        onCopied()
                    }
                    SmallButton(tr("inv_share"), icon: Icon.share, kind: .primary, action: onShare)
                }
            } else {
                OfflineNote(tr("inv_need_network"))
            }
        }
    }
}

#Preview {
    VStack {
        JoinLinkCard(trip: MembersPreviewData.trip, onShowQr: {}, onShare: {}, onCopied: {})
        JoinLinkCard(trip: MembersPreviewData.tripWithoutLink, onShowQr: {}, onShare: {}, onCopied: {})
    }
    .padding()
    .background(AppColor.background)
}
