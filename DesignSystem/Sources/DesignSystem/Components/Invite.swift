import CoreImage.CIFilterBuiltins
import SwiftUI
import UIKit

/// QR of a join URL, generated on device (MOBILE §4: CoreImage `CIQRCodeGenerator`).
public struct QrCodeImage: View {
    private let url: URL

    public init(url: URL) { self.url = url }

    public var body: some View {
        Group {
            if let image = Self.render(url) {
                Image(uiImage: image).interpolation(.none).resizable().scaledToFit()
            } else {
                RoundedRectangle(cornerRadius: Radius.sm).fill(AppColor.surfaceContainerHighest)
            }
        }
        .accessibilityHidden(true)
    }

    static func render(_ url: URL) -> UIImage? {
        let filter = CIFilter.qrCodeGenerator()
        filter.message = Data(url.absoluteString.utf8)
        filter.correctionLevel = "M"
        guard let output = filter.outputImage?.transformed(by: CGAffineTransform(scaleX: 10, y: 10)),
              let cgImage = CIContext().createCGImage(output, from: output.extent) else { return nil }
        return UIImage(cgImage: cgImage)
    }
}

/// "Mời bạn bè" short sheet (SCR-028 §1.2): send link via the share sheet, open the full-screen QR, copy.
public struct InviteSheet: View {
    private let tripTitle: String
    private let joinURL: URL?
    private let isArchived: Bool
    private let onShowQr: () -> Void
    private let onCopied: () -> Void

    public init(tripTitle: String, joinURL: URL?, isArchived: Bool, onShowQr: @escaping () -> Void, onCopied: @escaping () -> Void) {
        self.tripTitle = tripTitle
        self.joinURL = joinURL
        self.isArchived = isArchived
        self.onShowQr = onShowQr
        self.onCopied = onCopied
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: Spacing.md) {
            SheetTitle(tr("inv_title", ["trip": tripTitle]), message: tr("inv_subtitle"))
            if isArchived {
                OfflineNote(tr("inv_archived"))
            } else if let joinURL {
                HStack(spacing: Spacing.sm) {
                    ShareLink(item: joinURL, message: Text(tr("inv_message", ["trip": tripTitle, "link": joinURL.absoluteString]))) {
                        ButtonLabel(title: tr("inv_send_link"), icon: Icon.send, isLoading: false)
                    }
                    .buttonStyle(PillButtonStyle(background: AppColor.primary, foreground: AppColor.onPrimary))
                    SecondaryButton(tr("inv_show_qr"), icon: Icon.qr, action: onShowQr)
                }
                JoinLinkField(url: joinURL, onCopied: onCopied)
            } else {
                OfflineNote(tr("inv_need_network"))
            }
        }
        .padding(Spacing.lg)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(AppColor.surfaceContainerLow)
    }
}

/// "…/i/k3P9xQ2m | Sao chép" (invite sheet, Members link card).
public struct JoinLinkField: View {
    private let url: URL
    private let onCopied: () -> Void

    public init(url: URL, onCopied: @escaping () -> Void) {
        self.url = url
        self.onCopied = onCopied
    }

    public var body: some View {
        HStack(spacing: Spacing.sm) {
            Image(systemName: Icon.link).foregroundStyle(AppColor.onSurfaceVariant)
            Text(url.absoluteString).typeStyle(.bodySmall).lineLimit(1).truncationMode(.head).frame(maxWidth: .infinity, alignment: .leading)
            SmallButton(tr("inv_copy"), icon: Icon.copy, kind: .secondary) {
                UIPasteboard.general.url = url
                onCopied()
            }
        }
        .modifier(FieldChrome(isFocused: false, hasError: false))
    }
}

/// Full-screen QR (not a page of the sheet). Raises screen brightness while visible.
public struct QrCodeScreen: View {
    private let url: URL
    private let tripTitle: String
    private let symbol: String
    private let tint: TripTint
    private let dates: String?
    private let onClose: () -> Void
    @State private var savedBrightness: CGFloat?

    public init(url: URL, tripTitle: String, symbol: String, tint: TripTint, dates: String?, onClose: @escaping () -> Void) {
        self.url = url
        self.tripTitle = tripTitle
        self.symbol = symbol
        self.tint = tint
        self.dates = dates
        self.onClose = onClose
    }

    public var body: some View {
        VStack(spacing: Spacing.lg) {
            Spacer()
            QrCodeImage(url: url).frame(maxWidth: 260).padding(Spacing.lg)
                .background(Color.white, in: RoundedRectangle(cornerRadius: Radius.lg))
            HStack(spacing: Spacing.sm) {
                TripIconBadge(symbol: symbol, tint: tint, size: .small)
                Text(tripTitle).typeStyle(.titleSheet)
            }
            if let dates { Text(dates).typeStyle(.bodySmall).foregroundStyle(AppColor.onSurfaceVariant) }
            Spacer()
            VStack(spacing: Spacing.sm) {
                if let image = shareImage {
                    ShareLink(item: Image(uiImage: image), preview: SharePreview(tripTitle, image: Image(uiImage: image))) {
                        ButtonLabel(title: tr("inv_share_qr_image"), icon: Icon.share, isLoading: false)
                    }
                    .buttonStyle(PillButtonStyle(background: AppColor.primary, foreground: AppColor.onPrimary))
                }
                GhostButton(tr("inv_qr_close"), action: onClose)
            }
        }
        .padding(Spacing.lg)
        .background(AppColor.surface)
        .onAppear {
            let screen = Self.screen
            savedBrightness = screen?.brightness
            screen?.brightness = 1
        }
        .onDisappear {
            if let savedBrightness { Self.screen?.brightness = savedBrightness }
        }
    }

    private static var screen: UIScreen? {
        (UIApplication.shared.connectedScenes.first as? UIWindowScene)?.screen
    }

    /// "Chia sẻ ảnh QR" PNG (03-trip-create): the QR with the trip name under it.
    private var shareImage: UIImage? {
        let renderer = ImageRenderer(content: QrShareCard(url: url, tripTitle: tripTitle))
        renderer.scale = 3
        return renderer.uiImage
    }
}

/// Content of the shared QR image: always light (white card, on-surface name) so it reads anywhere it is sent.
private struct QrShareCard: View {
    let url: URL
    let tripTitle: String

    var body: some View {
        VStack(spacing: Spacing.md) {
            QrCodeImage(url: url).frame(width: 260, height: 260)
            Text(tripTitle).typeStyle(.titleSheet).foregroundStyle(AppColor.onSurface)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 260)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(Spacing.xl)
        .background(Color.white)
        .environment(\.colorScheme, .light)
    }
}

/// "Mời bạn bè" at the top of the Members card (DESIGN): 64pt, 18pt corners, primary, card shadow; 44pt icon tile
/// (white 16 %, 14pt corners), 15/600 title + on-primary 78 % subtitle, trailing 22pt arrow.
public struct InviteFriendsButton: View {
    private let title: String
    private let subtitle: String
    private let action: () -> Void

    public init(title: String, subtitle: String, action: @escaping () -> Void) {
        self.title = title
        self.subtitle = subtitle
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            HStack(spacing: Spacing.md) {
                Image(systemName: Icon.userAdd)
                    .font(.system(size: ComponentSize.icon))
                    .frame(width: 44, height: 44)
                    .background(AppColor.onPrimary.opacity(Tokens.Component.Invite.tileAlpha), in: RoundedRectangle(cornerRadius: Tokens.Component.Invite.tileRadius))
                VStack(alignment: .leading, spacing: 0) {
                    Text(title).font(TypeStyle.titleCard.font(size: Tokens.Component.Invite.titleSize + 1))
                    Text(subtitle).typeStyle(.bodySmall).foregroundStyle(AppColor.onPrimaryMuted).lineLimit(1)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: Icon.chevronRight).font(.system(size: 17, weight: .medium))
            }
            .foregroundStyle(AppColor.onPrimary)
            .padding(.vertical, 10)
            .padding(.leading, 10)
            .padding(.trailing, Spacing.md)
            .frame(minHeight: 64)
            .background(AppColor.primary, in: RoundedRectangle(cornerRadius: Radius.invite))
            .panelShadow(cornerRadius: Radius.invite)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
    }
}

#Preview("Invite") {
    VStack {
        InviteSheet(tripTitle: "Đà Lạt cuối tuần", joinURL: URL(string: "https://tripbunchapp.com/i/k3P9xQ2mZ7vT1bW4nR8yLq"),
                    isArchived: false, onShowQr: {}, onCopied: {})
        InviteSheet(tripTitle: "Đà Lạt cuối tuần", joinURL: nil, isArchived: false, onShowQr: {}, onCopied: {})
    }
}

#Preview("QR full screen") {
    QrCodeScreen(
        url: URL(string: "https://tripbunchapp.com/i/k3P9xQ2mZ7vT1bW4nR8yLq") ?? URL(fileURLWithPath: "/"),
        tripTitle: "Đà Lạt cuối tuần", symbol: "airplane", tint: .blue, dates: "12/12 – 14/12", onClose: {}
    )
}

#Preview("Invite friends button") {
    InviteFriendsButton(title: "Mời bạn bè", subtitle: "Gửi link hoặc mã QR để vào chuyến đi") {}
        .padding()
        .background(AppColor.contentTray)
}
