import SwiftUI

/// Collapsible day block (DESIGN "Khối theo ngày"): white, 16pt corners, card shadow (none in a sheet). The header
/// (14/16 padding) has "Ngày n" 18/24 700 with a 22pt primary chevron that turns 180° when open, a one-line
/// 12/16 meta under it and the 16/24 700 total on the right. Open: header on secondary-container, rows below
/// (16pt side padding).
public struct DayBlock<Content: View>: View {
    private let title: String
    private let meta: String
    private let total: String?
    private let isInSheet: Bool
    @Binding private var isOpen: Bool
    private let content: Content
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(
        title: String, meta: String, total: String?, isOpen: Binding<Bool>, isInSheet: Bool = false,
        @ViewBuilder content: () -> Content
    ) {
        self.title = title
        self.meta = meta
        self.total = total
        _isOpen = isOpen
        self.isInSheet = isInSheet
        self.content = content()
    }

    public var body: some View {
        VStack(spacing: 0) {
            Button {
                // Height medium2 standard; items fade in short3 (DESIGN "Gập / mở khối ngày"). Reduce Motion: instant.
                withAnimation(Motion.standard(reduceMotion: reduceMotion, duration: Motion.medium2)) { isOpen.toggle() }
            } label: {
                HStack(alignment: .top, spacing: Spacing.md) {
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 6) {
                            Text(title).font(TypeStyle.figureMedium.font(size: 18)).foregroundStyle(AppColor.onSurface)
                            Image(systemName: Icon.expand)
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundStyle(AppColor.primary)
                                .frame(width: Tokens.Component.DayBlock.chevron, height: Tokens.Component.DayBlock.chevron)
                                .rotationEffect(.degrees(isOpen ? 180 : 0))
                                .animation(Motion.standard(reduceMotion: reduceMotion, duration: Motion.medium1), value: isOpen)
                        }
                        Text(meta).typeStyle(.bodySmall).foregroundStyle(AppColor.onSurfaceVariant).lineLimit(1)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    if let total { MoneyText(total, style: .figureMedium) }
                }
                .padding(.vertical, Tokens.Component.DayBlock.headerPadding[0])
                .padding(.horizontal, Tokens.Component.DayBlock.headerPadding[1])
                .background(isOpen ? AppColor.secondaryContainer : AppColor.card)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityAddTraits(.isHeader)
            .accessibilityValue(Text(isOpen ? tr("ext_budget_day_expanded") : tr("ext_budget_day_collapsed")))
            if isOpen {
                VStack(spacing: 0) { content }
                    .padding(.horizontal, Tokens.Component.DayBlock.listPaddingH)
                    .transition(.opacity.animation(reduceMotion ? nil : .linear(duration: Motion.short3).delay(Tokens.Motion.Stagger.dayBlockItems)))
            }
        }
        .background(AppColor.card)
        .clipShape(RoundedRectangle(cornerRadius: Radius.lg))
        .modifier(DayBlockShadow(enabled: !isInSheet))
    }
}

private struct DayBlockShadow: ViewModifier {
    let enabled: Bool
    func body(content: Content) -> some View { if enabled { content.panelShadow(cornerRadius: Radius.lg) } else { content } }
}

#Preview("Day block") {
    VStack(spacing: Spacing.lg) {
        DayBlock(title: "Ngày 1", meta: "Thứ sáu 12/12 · 3 khoản", total: "1.250.000đ", isOpen: .constant(true)) {
            ListRow(title: "Vé cáp treo", value: "600.000đ")
            RowDivider()
            ListRow(title: "Ăn trưa", value: "650.000đ")
        }
        DayBlock(title: "Ngày 2", meta: "Thứ bảy 13/12 · 0 khoản", total: "0đ", isOpen: .constant(false)) { EmptyView() }
    }
    .padding()
    .background(AppColor.contentTray)
}
