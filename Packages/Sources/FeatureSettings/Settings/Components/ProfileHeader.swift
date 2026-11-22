import CoreModelUI
import DesignSystem
import SwiftUI
import UserDomain

/// Profile row inside the band (SCR-024 §1.1): avatar, name (tap → edit), sign-in line; guests also get the
/// "Guest" tag, the device-only warning and "Đăng nhập bằng Google".
struct ProfileHeader: View {
    let user: User
    let onEditName: () -> Void
    let onUpgrade: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.md) {
            Button(action: onEditName) {
                HStack(spacing: Spacing.md) {
                    MemberAvatar(name: user.displayName, seed: user.id.rawValue)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(user.displayName).typeStyle(.bodyStrong).lineLimit(1)
                        Text(statusLine).typeStyle(.caption).foregroundStyle(AppColor.onPrimaryMuted).lineLimit(1)
                    }
                    Spacer(minLength: Spacing.sm)
                    if user.isGuest { Tag(tr("prf_guest_tag"), style: .onBand) }
                    Image(systemName: Icon.chevronRight).imageScale(.small)
                }
                .foregroundStyle(AppColor.onPrimary)
                .frame(minHeight: TouchTarget.row)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .combine)
            .accessibilityHint(tr("prf_display_name"))
            if user.isGuest {
                Label { Text(tr("prf_guest_warning")) } icon: { Image(systemName: Icon.warning) }
                    .typeStyle(.caption)
                    .foregroundStyle(AppColor.onPrimary)
                GoogleButton(tr("prf_guest_sign_in_google"), action: onUpgrade)
            }
        }
    }

    private var statusLine: String {
        guard !user.isGuest else { return tr("prf_not_signed_in") }
        // ponytail: Google is the only provider in 1.0.0 (FR-USER-01); read sign-in methods from getMe when more exist.
        return tr("prf_signed_in_with", ["method": tr("prf_method_google"), "email": user.email ?? ""])
    }
}

/// 3-icon appearance switch: phone = system, sun = light, moon = dark (wireframe 02).
struct ThemeSegment: View {
    let selection: ThemePreference
    let onSelect: (ThemePreference) -> Void

    var body: some View {
        HStack(spacing: 0) {
            ForEach(ThemePreference.allCases, id: \.self) { theme in
                let isOn = theme == selection
                Button { onSelect(theme) } label: {
                    Image(systemName: Self.icon(theme))
                        .foregroundStyle(isOn ? AppColor.onPrimaryContainer : AppColor.onSurfaceMuted)
                        .frame(width: 40, height: 32)
                        .background { if isOn { RoundedRectangle(cornerRadius: 9).fill(AppColor.surface) } }
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Self.label(theme))
                .accessibilityAddTraits(isOn ? .isSelected : [])
            }
        }
        .padding(3)
        .background(AppColor.outline, in: RoundedRectangle(cornerRadius: Radius.md))
    }

    static func icon(_ theme: ThemePreference) -> String {
        switch theme {
        case .system: Icon.themeSystem
        case .light: Icon.themeLight
        case .dark: Icon.themeDark
        }
    }

    static func label(_ theme: ThemePreference) -> String {
        switch theme {
        case .system: tr("prf_theme_system")
        case .light: tr("prf_theme_light")
        case .dark: tr("prf_theme_dark")
        }
    }
}
