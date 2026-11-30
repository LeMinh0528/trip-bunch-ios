import SwiftUI

private typealias P = Tokens.Component.ProfileCard

/// Settings profile card in the header band (DESIGN signature): primary, 20pt corners, 16pt padding, on-primary
/// text; dashed route + pin motif bottom-right at 16–18 %; 52pt avatar (on-primary / primary) with a 3pt white
/// 28 % ring; name Title Large, secondary line on-primary 78 %. `trailing`: e.g. an edit button.
public struct ProfileCard<Trailing: View>: View {
    private let name: String
    private let initials: String
    private let subtitle: String?
    private let trailing: Trailing

    public init(name: String, initials: String, subtitle: String?, @ViewBuilder trailing: () -> Trailing = { EmptyView() }) {
        self.name = name
        self.initials = initials
        self.subtitle = subtitle
        self.trailing = trailing()
    }

    public var body: some View {
        HStack(spacing: Spacing.lg) {
            Text(initials)
                .font(TypeStyle.titleLarge.font(size: 20))
                .foregroundStyle(AppColor.profileCard)
                .frame(width: P.avatar, height: P.avatar)
                .background(AppColor.onProfileCard, in: Circle())
                .padding(P.avatarRing)
                .background(AppColor.alpha(AppColor.onProfileCard, P.ringAlpha, dark: 0.22), in: Circle())
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(name).typeStyle(.titleLarge).lineLimit(1)
                if let subtitle { Text(subtitle).typeStyle(.bodySmall).foregroundStyle(AppColor.onProfileCard.opacity(P.mutedMix)).lineLimit(1) }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            trailing
        }
        .foregroundStyle(AppColor.onProfileCard)
        .padding(Spacing.lg)
        .background {
            ZStack(alignment: .bottomTrailing) {
                AppColor.profileCard
                RouteMotif().stroke(AppColor.onProfileCard.opacity(P.routeAlpha), style: StrokeStyle(lineWidth: 2, lineCap: .round, dash: [4, 6]))
                    .frame(width: 140, height: 70)
                Image(systemName: Icon.pin).font(.system(size: 22, weight: .semibold))
                    .foregroundStyle(AppColor.onProfileCard.opacity(P.pinAlpha))
                    .padding(.trailing, 18).padding(.bottom, 44)
            }
            .accessibilityHidden(true)
        }
        .clipShape(RoundedRectangle(cornerRadius: P.radius))
        .accessibilityElement(children: .combine)
    }

    private struct RouteMotif: Shape {
        func path(in rect: CGRect) -> Path {
            var path = Path()
            path.move(to: CGPoint(x: rect.minX, y: rect.maxY))
            path.addCurve(to: CGPoint(x: rect.maxX - 26, y: rect.minY + 26),
                          control1: CGPoint(x: rect.midX - 10, y: rect.maxY - 6),
                          control2: CGPoint(x: rect.midX, y: rect.minY + 10))
            return path
        }
    }
}

#Preview("Profile card") {
    ProfileCard(name: "Minh Lê", initials: "ML", subtitle: "minh@example.com")
        .padding()
        .background(AppColor.contentTray)
}
