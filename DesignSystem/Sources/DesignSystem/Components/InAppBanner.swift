import SwiftUI
import UIKit

/// One in-app banner (wireframe 14 `.inoti`): what another member just did, shown over every screen.
public struct InAppBannerMessage: Identifiable, Equatable {
    public enum Lead: Equatable {
        /// Chat: the sender's letter avatar.
        case avatar(name: String, seed: String)
        /// Everything else: a filled SF Symbol on a tinted tile.
        case icon(String, Tone)
    }

    public enum Tone: Sendable {
        case primary, warning, success, muted
    }

    /// Kept when the banner is merged into (chat of the same trip): the card stays, its timer restarts.
    public let id: String
    /// New for every value: restarts the auto-hide timer and the announcement.
    let stamp = UUID()
    public let lead: Lead
    public let title: String
    public let subline: String
    public let body: String
    public let actionTitle: String?
    /// Tap on the card or on its action.
    public let open: @MainActor () -> Void

    public init(
        id: String, lead: Lead, title: String, subline: String, body: String, actionTitle: String? = nil,
        open: @escaping @MainActor () -> Void
    ) {
        self.id = id
        self.lead = lead
        self.title = title
        self.subline = subline
        self.body = body
        self.actionTitle = actionTitle
        self.open = open
    }

    public static func == (lhs: InAppBannerMessage, rhs: InAppBannerMessage) -> Bool { lhs.stamp == rhs.stamp }
}

/// Full-screen layer showing `message` under the status bar: slides down in `enterMs` (Reduce Motion: fades), hides
/// after `autoHideMs` (`autoHideActionMs` with an action), swipe up dismisses, tap opens. Announced politely, focus
/// stays where it was. Empty space lets touches through.
public struct InAppBannerHost: View {
    @Binding private var message: InAppBannerMessage?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var dragY: CGFloat = 0
    private typealias T = Tokens.Component.InAppBanner

    public init(message: Binding<InAppBannerMessage?>) { _message = message }

    public var body: some View {
        VStack(spacing: 0) {
            if let shown = message {
                InAppBannerCard(message: shown) { open(shown) }
                    .offset(y: min(dragY, 0))
                    .gesture(swipeUp)
                    .accessibilityAction(.escape) { message = nil }
                    .padding(.horizontal, T.marginH)
                    .padding(.top, T.top)
                    .id(shown.id)
                    .transition(.asymmetric(
                        insertion: reduceMotion ? .opacity : .move(edge: .top).combined(with: .opacity),
                        removal: (reduceMotion ? AnyTransition.opacity : .move(edge: .top).combined(with: .opacity))
                            .animation(Motion.exit(reduceMotion: reduceMotion, moves: true))
                    ))
                    .task(id: shown.stamp) {
                        Self.announce(shown)
                        let ms = shown.actionTitle == nil ? T.autoHideMs : T.autoHideActionMs
                        try? await Task.sleep(nanoseconds: UInt64(ms) * 1_000_000)
                        if message?.stamp == shown.stamp { message = nil }
                    }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .animation(Motion.enter(reduceMotion: reduceMotion, duration: T.enterMs / 1000), value: message?.id)
        .onChange(of: message?.id) { _ in dragY = 0 }
    }

    private func open(_ shown: InAppBannerMessage) {
        message = nil
        shown.open()
    }

    private var swipeUp: some Gesture {
        DragGesture(minimumDistance: 8)
            .onChanged { dragY = min($0.translation.height, 0) }
            .onEnded { value in
                if value.predictedEndTranslation.height < -40 {
                    message = nil
                } else {
                    withAnimation(Motion.standard(reduceMotion: reduceMotion)) { dragY = 0 }
                }
            }
    }

    private static func announce(_ message: InAppBannerMessage) {
        let spoken = [message.title, message.subline, message.body].joined(separator: ". ")
        UIAccessibility.post(
            notification: .announcement,
            argument: NSAttributedString(string: spoken, attributes: [.accessibilitySpeechQueueAnnouncement: true])
        )
    }
}

/// The card: [lead 40] [title 600 15/20 · subline 500 12/16 · body 400 14/20 · optional primary pill], grab handle.
struct InAppBannerCard: View {
    let message: InAppBannerMessage
    let open: () -> Void
    private typealias T = Tokens.Component.InAppBanner

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: T.radius, style: .continuous)
        HStack(alignment: .top, spacing: T.gap) {
            lead.accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 0) {
                Text(message.title).typeStyle(.labelLarge).foregroundStyle(AppColor.onSurface).lineLimit(2)
                Text(message.subline).typeStyle(.labelSmall).foregroundStyle(AppColor.onSurfaceVariant).lineLimit(1)
                    .padding(.top, 1)
                Text(message.body).typeFace(.bodyMedium, size: T.bodySize, lineHeight: T.bodyLine)
                    .foregroundStyle(AppColor.onSurface).lineLimit(2)
                    .padding(.top, 2)
                if let title = message.actionTitle {
                    Button(action: open) {
                        Text(title).typeFace(.labelLarge, size: 14, lineHeight: 20).lineLimit(1)
                            .padding(.horizontal, T.actionPaddingH)
                            .frame(height: T.actionHeight)
                            .foregroundStyle(AppColor.onPrimary)
                            .background(AppColor.primary, in: Capsule())
                    }
                    .buttonStyle(.plain)
                    .padding(.top, T.actionTop)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.top, T.paddingTop)
        .padding(.leading, T.paddingStart)
        .padding(.trailing, T.paddingEnd)
        .padding(.bottom, T.paddingBottom)
        .background(AppColor.surfaceContainerLowest, in: shape)
        .overlay(alignment: .bottom) {
            Capsule().fill(AppColor.outlineVariant)
                .frame(width: T.handleWidth, height: T.handleHeight)
                .padding(.bottom, T.handleBottom)
        }
        .overlay(shape.strokeBorder(AppColor.outlineVariant, lineWidth: T.border))
        .inAppBannerShadow()
        .contentShape(shape)
        .onTapGesture(perform: open)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { open() }
    }

    @ViewBuilder private var lead: some View {
        switch message.lead {
        case .avatar(let name, let seed):
            MemberAvatar(name: name, seed: seed, size: .medium)
        case .icon(let symbol, let tone):
            let (fill, glyph): (Color, Color) = switch tone {
            case .primary: (AppColor.primaryContainer, AppColor.onPrimaryContainer)
            case .warning: (AppColor.warningContainer, AppColor.onWarningContainer)
            case .success: (AppColor.successContainer, AppColor.onSuccessContainer)
            case .muted: (AppColor.surfaceContainerHigh, AppColor.onSurfaceVariant)
            }
            Image(systemName: symbol).symbolVariant(.fill)
                .font(.system(size: T.leadIcon))
                .foregroundStyle(glyph)
                .frame(width: T.lead, height: T.lead)
                .background(fill, in: RoundedRectangle(cornerRadius: T.leadRadius, style: .continuous))
        }
    }
}

#Preview {
    InAppBannerHost(message: .constant(InAppBannerMessage(
        id: "x", lead: .icon(Icon.flag, .warning), title: "Minh đã kết thúc hành trình",
        subline: "Chi phí · Đà Lạt cuối tuần · vừa xong", body: "Bạn cần trả Lan 200.000đ.", actionTitle: "Xem cách trả", open: {}
    )))
}
