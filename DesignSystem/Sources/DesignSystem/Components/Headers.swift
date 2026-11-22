import SwiftUI

/// Teal band of the root tabs (DESIGN "Band Rule" / "Clear Band Rule"): big title, trailing icon actions,
/// and the tab's own controls (segment, period stepper) inside the band. Content starts below it.
public struct BrandHeader<Trailing: View, Bottom: View>: View {
    private let title: String
    private let trailing: Trailing
    private let bottom: Bottom

    public init(
        _ title: String,
        @ViewBuilder trailing: () -> Trailing = { EmptyView() },
        @ViewBuilder bottom: () -> Bottom = { EmptyView() }
    ) {
        self.title = title
        self.trailing = trailing()
        self.bottom = bottom()
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: Spacing.md) {
            HStack {
                Text(title)
                    .typeStyle(.titleLarge)
                    .foregroundStyle(AppColor.onPrimary)
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                trailing
            }
            bottom
        }
        .padding(.horizontal, Spacing.lg)
        .padding(.top, Spacing.sm)
        .padding(.bottom, Spacing.md)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(AppColor.primary.ignoresSafeArea(edges: .top))
    }
}

/// 44pt icon button for the teal band (translucent white tile).
public struct BandIconButton: View {
    private let icon: String
    private let accessibilityLabel: String
    private let action: () -> Void

    public init(_ icon: String, accessibilityLabel: String, action: @escaping () -> Void) {
        self.icon = icon
        self.accessibilityLabel = accessibilityLabel
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(AppColor.onPrimary)
                .frame(width: 36, height: 36)
                .background(Color.white.opacity(0.14), in: RoundedRectangle(cornerRadius: Radius.icon))
                .frame(minWidth: TouchTarget.minimum, minHeight: TouchTarget.minimum)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(accessibilityLabel)
    }
}

/// Plain icon button for white top bars / toolbars.
public struct TopBarIconButton: View {
    private let icon: String
    private let accessibilityLabel: String
    private let action: () -> Void

    public init(_ icon: String, accessibilityLabel: String, action: @escaping () -> Void) {
        self.icon = icon
        self.accessibilityLabel = accessibilityLabel
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(AppColor.onSurface)
                .frame(minWidth: TouchTarget.minimum, minHeight: TouchTarget.minimum)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(accessibilityLabel)
    }
}

extension View {
    /// White top bar of pushed sub-screens and forms (DESIGN "Band Rule"): inline title + optional caption.
    public func topBar(_ title: String, subtitle: String? = nil) -> some View {
        navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(AppColor.surface, for: .navigationBar)
            .toolbarBackground(.visible, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .principal) {
                    VStack(spacing: 0) {
                        Text(title).typeStyle(.title).foregroundStyle(AppColor.onSurface).lineLimit(1)
                        if let subtitle {
                            Text(subtitle).typeStyle(.caption).foregroundStyle(AppColor.onSurfaceMuted).lineLimit(1)
                        }
                    }
                    .accessibilityElement(children: .combine)
                    .accessibilityAddTraits(.isHeader)
                }
            }
    }

    /// "X" close action for modal forms (no swipe-to-dismiss, CODING_RULES §7.3).
    public func closeButton(action: @escaping () -> Void) -> some View {
        toolbar {
            ToolbarItem(placement: .cancellationAction) {
                TopBarIconButton(Icon.close, accessibilityLabel: tr("action_close"), action: action)
            }
        }
    }

    /// Root-tab / band screens draw their own header.
    public func hidesNavigationBar() -> some View { toolbar(.hidden, for: .navigationBar) }
}

#Preview("Headers") {
    VStack(spacing: 0) {
        BrandHeader("Chuyến đi", trailing: {
            BandIconButton(Icon.calendar, accessibilityLabel: "Lịch chuyến đi") {}
        }, bottom: {
            BandSegmentedControl(options: ["Tất cả", "Yêu thích", "Đã lưu trữ"], selection: .constant(0))
        })
        Spacer()
    }
    .background(AppColor.background)
}
