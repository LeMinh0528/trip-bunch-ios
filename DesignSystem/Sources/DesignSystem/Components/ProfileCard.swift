import SwiftUI

private typealias P = Tokens.Component.ProfileCard

/// Settings profile card in the header band (DESIGN signature, design-01): primary (dark: primary-container), 16pt
/// corners, 16pt padding, on-primary text, the balance card's guilloche pattern; 52pt avatar (on-primary / primary) with a 3pt white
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
        .background { AppColor.profileCard.overlay { GuillochePattern().accessibilityHidden(true) } }
        .clipShape(RoundedRectangle(cornerRadius: Tokens.Shape.Custom.profileCard))
        .accessibilityElement(children: .combine)
    }
}

#Preview("Profile card") {
    ProfileCard(name: "Minh Lê", initials: "ML", subtitle: "minh@example.com")
        .padding()
        .background(AppColor.contentTray)
}
