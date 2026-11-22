import SwiftUI

/// Disc illustration of empty/error states: a main tile with up to two satellite icons.
public struct Illustration: View {
    private let main: String
    private let satellites: [String]

    public init(_ main: String, satellites: [String] = []) {
        self.main = main
        self.satellites = satellites
    }

    public var body: some View {
        ZStack {
            Circle().fill(AppColor.primaryContainer).frame(width: 112, height: 112)
            Image(systemName: main)
                .font(.system(size: 30, weight: .medium))
                .foregroundStyle(AppColor.onPrimary)
                .frame(width: 60, height: 60)
                .background(AppColor.primary, in: RoundedRectangle(cornerRadius: Radius.lg))
            ForEach(Array(satellites.prefix(2).enumerated()), id: \.offset) { index, icon in
                Image(systemName: icon)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(AppColor.onPrimaryContainer)
                    .frame(width: 30, height: 30)
                    .background(AppColor.surface, in: Circle())
                    .panelShadow()
                    .offset(x: index == 0 ? -48 : 48, y: index == 0 ? -30 : 32)
            }
        }
        .frame(height: 130)
        .accessibilityHidden(true)
    }
}

/// Empty state and full-screen message (E7): illustration, title, body, up to two actions.
public struct EmptyState<Actions: View>: View {
    private let illustration: Illustration
    private let title: String
    private let message: String?
    private let actions: Actions

    public init(
        illustration: Illustration, title: String, message: String? = nil,
        @ViewBuilder actions: () -> Actions = { EmptyView() }
    ) {
        self.illustration = illustration
        self.title = title
        self.message = message
        self.actions = actions()
    }

    public var body: some View {
        VStack(spacing: Spacing.md) {
            illustration
            Text(title).typeStyle(.title).foregroundStyle(AppColor.onSurface).multilineTextAlignment(.center)
            if let message {
                Text(message).typeStyle(.body).foregroundStyle(AppColor.onSurfaceMuted).multilineTextAlignment(.center)
            }
            VStack(spacing: Spacing.sm) { actions }.padding(.top, Spacing.sm)
        }
        .padding(.horizontal, Spacing.xl)
        .padding(.vertical, Spacing.xl)
        .frame(maxWidth: .infinity)
    }
}

/// E7 full-screen error with "Thử lại" (offline / server / gone variants pass their own copy).
public struct ErrorState: View {
    private let title: String
    private let message: String
    private let retryTitle: String
    private let onRetry: (() -> Void)?

    public init(title: String, message: String, retryTitle: String = tr("action_retry"), onRetry: (() -> Void)?) {
        self.title = title
        self.message = message
        self.retryTitle = retryTitle
        self.onRetry = onRetry
    }

    public var body: some View {
        EmptyState(illustration: Illustration(Icon.offline), title: title, message: message) {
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
            .frame(maxWidth: .infinity, minHeight: 240)
            .accessibilityLabel(tr("common_loading"))
    }
}

/// Grey skeleton bar used while a block is loading (wireframe ".ph").
public struct SkeletonBar: View {
    private let width: CGFloat?
    public init(width: CGFloat? = nil) { self.width = width }
    public var body: some View {
        RoundedRectangle(cornerRadius: 6).fill(AppColor.outline).frame(width: width, height: 12)
            .accessibilityHidden(true)
    }
}

/// E6: one block failed, the rest of the screen still works.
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
        HStack(alignment: .top, spacing: Spacing.md) {
            Image(systemName: Icon.offline).foregroundStyle(AppColor.onSurfaceMuted)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).typeStyle(.bodyStrong).foregroundStyle(AppColor.onSurface)
                if let message { Text(message).typeStyle(.caption).foregroundStyle(AppColor.onSurfaceMuted) }
            }
            Spacer(minLength: 0)
            if let onRetry { SmallButton(tr("action_retry"), action: onRetry) }
        }
        .padding(Spacing.md)
        .background(AppColor.surface, in: RoundedRectangle(cornerRadius: Radius.md))
        .overlay(RoundedRectangle(cornerRadius: Radius.md).stroke(AppColor.outline, style: StrokeStyle(lineWidth: 1, dash: [5, 4])))
    }
}

/// E2: "Cần mạng để …" line under a disabled online-only action.
public struct OfflineNote: View {
    private let text: String
    public init(_ text: String) { self.text = text }
    public var body: some View {
        Label { Text(text) } icon: { Image(systemName: Icon.offline) }
            .typeStyle(.caption)
            .foregroundStyle(AppColor.onSurfaceMuted)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Inline E3 box above the only button of a screen (sign-in, guest start).
public struct InlineErrorBox: View {
    private let title: String
    private let message: String

    public init(title: String, message: String) {
        self.title = title
        self.message = message
    }

    public var body: some View {
        HStack(alignment: .top, spacing: Spacing.sm) {
            Image(systemName: Icon.alert).foregroundStyle(AppColor.negative)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).typeStyle(.bodyStrong)
                Text(message).typeStyle(.caption)
            }
            .foregroundStyle(AppColor.onSurface)
            Spacer(minLength: 0)
        }
        .padding(Spacing.md)
        .background(AppColor.negativeContainer, in: RoundedRectangle(cornerRadius: Radius.md))
        .accessibilityElement(children: .combine)
    }
}

#Preview("States") {
    ScrollView {
        VStack(spacing: Spacing.lg) {
            EmptyState(
                illustration: Illustration(Icon.planeDeparture, satellites: [Icon.pin, Icon.users]),
                title: "Chưa có chuyến đi nào",
                message: "Tạo chuyến đi đầu tiên rồi mời bạn bè tham gia bằng link hoặc mã QR"
            ) {
                PrimaryButton("Tạo trip", icon: Icon.add) {}
                GhostButton("Tham gia bằng mã QR", icon: Icon.scanQr) {}
            }
            ErrorState(title: "Không tải được trip", message: "Có lỗi khi tải trip. Thử lại sau ít phút.") {}
            BlockError(title: "Không tải được lịch sử sửa", message: "Có lỗi khi tải, các phần khác vẫn dùng được") {}
            OfflineNote("Cần mạng để chốt sổ")
            InlineErrorBox(title: "Đăng nhập không thành công", message: "Google chưa xác nhận được tài khoản.")
            LoadingState()
        }
        .padding()
    }
    .background(AppColor.background)
}
