import SwiftUI

private typealias E = Tokens.Component.EmptyCard

/// Illustration of empty/error states: a hand-drawn SVG (vector preserved) or 3x PNG of
/// `docs/design-system/illustrations` (asset catalog), shown at its frame (136×116; DESIGN "Minh hoạ"). Decorative only.
public struct Illustration: View {
    public enum Asset: String, Sendable, CaseIterable {
        case emptyTrips = "empty-trips", emptyTripsScene = "empty-trips-scene", emptyFavoritesScene = "empty-favorites-scene"
        case emptyArchiveScene = "empty-archive-scene", emptyFavorites = "empty-favorites", emptyArchive = "empty-archive"
        case emptyItinerary = "empty-itinerary", emptyExpenses = "empty-expenses", emptyMembers = "empty-members"
        case emptyNoDates = "empty-no-dates", emptyChat = "empty-chat", chatError = "chat-error"
        /// SCR-005 "Chưa có ngày đi" card art, mint tile baked in: calendar + pencil (owner) / calendar + × (member).
        case noDatesOwner = "no-dates-owner", noDatesMember = "no-dates-member"
        case tripCreated = "trip-created", offline, loadError = "load-error", linkExpired = "link-expired"
        case requestDeclined = "request-declined", pasteLink = "paste-link", cameraDenied = "camera-denied"
        case pendingApproval = "pending-approval"
        case statsEmptyExpensesMini = "stats-empty-expenses-mini", statsEmptyTripsMini = "stats-empty-trips-mini"

        /// `assets.illustrations.frame` and the per-file exceptions.
        var size: CGSize {
            switch self {
            case .tripCreated:
                CGSize(width: Tokens.Component.CreatedIllustration.frame[0], height: Tokens.Component.CreatedIllustration.frame[1])
            case .pendingApproval: CGSize(width: 216, height: 60)
            case .statsEmptyExpensesMini, .statsEmptyTripsMini:
                CGSize(width: Tokens.Component.EmptyCard.mini[0], height: Tokens.Component.EmptyCard.mini[1])
            case .noDatesOwner, .noDatesMember: CGSize(width: 44, height: 44)
            // Wide designer scenes (2026-12-23/24: itinerary, wishlist, no dates, expenses, paste link, chat, camera denied, request declined, link expired, members, chat error): 588×348
            // art, wider frame so it is not squeezed; 2026-12-24 ×1.14 (224×132, was 196×116) so it reads at a glance.
            case .emptyItinerary, .emptyFavorites, .emptyNoDates, .emptyExpenses, .pasteLink, .emptyChat, .cameraDenied, .requestDeclined, .linkExpired, .emptyMembers, .chatError:
                CGSize(width: 224, height: 132)
            case .emptyTripsScene:
                CGSize(width: Tokens.Component.EmptyTrips.illustrationWidth, height: Tokens.Component.EmptyTrips.illustrationHeight)
            case .emptyFavoritesScene, .emptyArchiveScene:
                CGSize(width: Tokens.Component.EmptyTrips.tabIllustrationWidth, height: Tokens.Component.EmptyTrips.tabIllustrationHeight)
            default: CGSize(width: 136, height: 116)
            }
        }
    }

    private let asset: Asset
    private let scale: CGFloat

    /// `scale`: 0.7 for the inline invite empty state of the Members tab (`empty-members`, "thu .7"); smaller frames
    /// on screens with a FAB (SCR-005).
    public init(_ asset: Asset, scale: CGFloat = 1) {
        self.asset = asset
        self.scale = scale
    }

    public var body: some View {
        let image = Image(asset.rawValue, bundle: .module).resizable()
        Group {
            if [.emptyTripsScene, .emptyFavoritesScene, .emptyArchiveScene].contains(asset) {  // wide scene: as wide as the column, at most its frame
                image.aspectRatio(asset.size.width / asset.size.height, contentMode: .fit).frame(maxWidth: asset.size.width * scale)
            } else {
                image.frame(width: asset.size.width * scale, height: asset.size.height * scale)
            }
        }
        .accessibilityHidden(true)
    }
}

/// `pending-approval` (SCR-016) with its amber ring pulsing around the clock (1.8 s; static with Reduce Motion).
public struct PendingApprovalIllustration: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isPulsing = false

    public init() {}

    public var body: some View {
        Illustration(.pendingApproval)
            .overlay {
                if !reduceMotion {
                    // The SVG `.pulse` circle: r 18 around (108, 30), scale .9 → 1.35, opacity .9 → 0.
                    Circle().stroke(AppColor.trip(.amber), lineWidth: 2)
                        .frame(width: 36, height: 36)
                        .scaleEffect(isPulsing ? 1.35 : 0.9)
                        .opacity(isPulsing ? 0 : 0.9)
                        .onAppear {
                            withAnimation(.timingCurve(0.16, 1, 0.3, 1, duration: 1.8).repeatForever(autoreverses: false)) {
                                isPulsing = true
                            }
                        }
                }
            }
            .accessibilityHidden(true)
    }
}

/// Empty state and full-screen message (E7): illustration, title, body, up to two actions.
public struct EmptyState<Actions: View>: View {
    private let illustration: Illustration
    private let title: String
    private let message: String?
    private let titleStyle: TypeStyle
    private let actions: Actions

    /// `titleStyle`: `.titleSmall` (wireframe `.b`) for most empty states, `.titleLarge` (`.title`) for full-screen outcomes.
    public init(
        illustration: Illustration, title: String, message: String? = nil, titleStyle: TypeStyle = .titleSmall,
        @ViewBuilder actions: () -> Actions = { EmptyView() }
    ) {
        self.illustration = illustration
        self.titleStyle = titleStyle
        self.title = title
        self.message = message
        self.actions = actions()
    }

    public var body: some View {
        // wireframe `.empty`: 12pt gaps, `.b` title (14/500), `.m` message (12/16), buttons sized to their label.
        VStack(spacing: Spacing.md) {
            illustration
            Text(title).typeStyle(titleStyle).foregroundStyle(AppColor.onSurface).multilineTextAlignment(.center)
            if let message {
                Text(message).typeStyle(.bodySmall).foregroundStyle(AppColor.onSurfaceVariant).multilineTextAlignment(.center)
            }
            VStack(spacing: Spacing.md) { actions }.fixedSize(horizontal: true, vertical: false)
        }
        .padding(.horizontal, Spacing.lg)
        .padding(.vertical, Spacing.xl)
        .frame(maxWidth: .infinity)
    }
}

/// Empty card of a list inside a screen that keeps its other cards (DESIGN "thẻ trống", SCR-026): one row on the
/// hue at 38 % (dark 30 %) over the card, 1.5pt dashed ring of the hue text at 30 % (dark 22 %), no shadow, 16pt
/// padding; the 60×56 mini illustration (`stats-empty-*-mini.svg`) and one 15/21 600 sentence.
public struct EmptyCard: View {
    private let text: String
    private let hue: Hue
    private let mini: Illustration.Asset

    /// `mini`: `.statsEmptyExpensesMini` (coral) or `.statsEmptyTripsMini` (blue).
    public init(_ text: String, hue: Hue, mini: Illustration.Asset) {
        self.text = text
        self.hue = hue
        self.mini = mini
    }

    public var body: some View {
        let shape = RoundedRectangle(cornerRadius: Radius.md)
        HStack(spacing: Spacing.lg) {
            Illustration(mini)
            Text(text)
                .typeStyle(.emptyCardText)
                .foregroundStyle(AppColor.onSurface)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(Spacing.lg)
        .background {
            shape.fill(AppColor.card).overlay(shape.fill(AppColor.alpha(hue.container, E.wash, dark: E.washDark)))
        }
        .overlay(shape.strokeBorder(
            AppColor.alpha(hue.on, E.borderAlpha, dark: E.borderAlphaDark),
            style: StrokeStyle(lineWidth: E.border, dash: [E.dash, E.dashGap])
        ))
    }
}

/// E7 full-screen error with "Thử lại" (offline / server / gone variants pass their own copy).
public struct ErrorState: View {
    private let title: String
    private let message: String
    private let retryTitle: String
    private let onRetry: (() -> Void)?
    private let illustration: Illustration.Asset

    /// `illustration`: `load-error` (server, gone) or `offline` (no network).
    public init(
        title: String, message: String, retryTitle: String = tr("action_retry"), illustration: Illustration.Asset = .loadError,
        onRetry: (() -> Void)?
    ) {
        self.illustration = illustration
        self.title = title
        self.message = message
        self.retryTitle = retryTitle
        self.onRetry = onRetry
    }

    public var body: some View {
        EmptyState(illustration: Illustration(illustration), title: title, message: message) {
            if let onRetry { PrimaryButton(retryTitle, icon: Icon.retry, action: onRetry) }
        }
    }
}

/// Centered spinner for the first load when nothing is cached.
public struct LoadingState: View {
    public init() {}
    public var body: some View {
        ProgressView()
            .controlSize(.large)
            .tint(AppColor.primary)
            .frame(maxWidth: .infinity, minHeight: 240)
            .accessibilityLabel(tr("common_loading"))
    }
}

/// Skeleton bar used while a block is loading (wireframe ".ph").
public struct SkeletonBar: View {
    private let width: CGFloat?
    public init(width: CGFloat? = nil) { self.width = width }
    public var body: some View {
        RoundedRectangle(cornerRadius: Radius.extraSmall).fill(AppColor.surfaceContainerHighest).frame(width: width, height: 12)
            .accessibilityHidden(true)
    }
}

/// E6: one block failed, the rest of the screen still works (wireframe `.blockerr`: white card, 24pt icon centred,
/// 14/500 title over a 14pt on-surface-variant line, Thử lại).
public struct BlockError: View {
    private let title: String
    private let message: String?
    private let onRetry: (() -> Void)?

    public init(title: String, message: String? = nil, onRetry: (() -> Void)?) {
        self.title = title
        self.message = message
        self.onRetry = onRetry
    }

    public var body: some View {
        HStack(alignment: .center, spacing: Spacing.md) {
            Image(systemName: Icon.offline).font(.system(size: ComponentSize.icon)).foregroundStyle(AppColor.onSurfaceVariant)
            VStack(alignment: .leading, spacing: 0) {
                Text(title).typeStyle(.titleSmall).foregroundStyle(AppColor.onSurface)
                if let message { Text(message).typeStyle(.bodyMedium).foregroundStyle(AppColor.onSurfaceVariant) }
            }
            Spacer(minLength: 0)
            if let onRetry { SmallButton(tr("action_retry"), action: onRetry) }
        }
        .padding(Spacing.lg)
        .background(AppColor.card, in: RoundedRectangle(cornerRadius: Radius.card))
        .cardOutline()
    }
}

/// E2: "Cần mạng để …" line under a disabled online-only action.
public struct OfflineNote: View {
    private let text: String
    public init(_ text: String) { self.text = text }
    public var body: some View {
        Label { Text(text) } icon: { Image(systemName: Icon.offline).font(.system(size: ComponentSize.iconMeta)) }
            .typeStyle(.bodySmall)
            .foregroundStyle(AppColor.onSurfaceVariant)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

#Preview("States") {
    ScrollView {
        VStack(spacing: Spacing.lg) {
            EmptyState(
                illustration: Illustration(.emptyTrips),
                title: "Chưa có chuyến đi nào",
                message: "Tạo chuyến đi đầu tiên rồi mời bạn bè tham gia bằng link hoặc mã QR"
            ) {
                PrimaryButton("Tạo chuyến đi", icon: Icon.add) {}
                GhostButton("Tham gia bằng mã QR", icon: Icon.scanQr) {}
            }
            EmptyCard("Chưa có khoản chi nào trong kỳ này", hue: .coral, mini: .statsEmptyExpensesMini)
            EmptyCard("Chưa có chuyến đi nào trong kỳ này", hue: .blue, mini: .statsEmptyTripsMini)
            PendingApprovalIllustration()
            ErrorState(title: "Không tải được chuyến đi", message: "Có lỗi khi tải. Thử lại sau ít phút.") {}
            BlockError(title: "Không tải được lịch sử sửa", message: "Có lỗi khi tải, các phần khác vẫn dùng được") {}
            OfflineNote("Cần mạng để chốt sổ")
            LoadingState()
        }
        .padding()
    }
    .background(AppColor.contentTray)
}
