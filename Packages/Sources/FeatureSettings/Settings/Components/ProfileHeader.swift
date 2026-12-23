import CoreModelUI
import DesignSystem
import SwiftUI
import UserDomain

/// Profile card in the header band (SCR-024 §1.1, DESIGN "Thẻ hồ sơ Cài đặt"): initials, name, sign-in line;
/// guests also get the "Khách" tag. Tap → edit the display name.
struct ProfileHeader: View {
    let user: User
    let onEditName: () -> Void

    var body: some View {
        Button(action: onEditName) {
            ProfileCard(name: user.displayName, initials: initials, subtitle: statusLine) {
                HStack(spacing: Spacing.sm) {
                    if user.isGuest { Tag(tr("prf_guest_tag"), style: .warning) }  // `.tag.on-brand` = warning container
                    Image(systemName: Icon.chevronRight).font(.system(size: ComponentSize.iconSmall))
                }
            }
        }
        .buttonStyle(.plain)
        .accessibilityHint(tr("prf_display_name"))
    }

    private var initials: String {
        user.displayName.split(separator: " ").prefix(2).compactMap { $0.first.map(String.init) }.joined().uppercased()
    }

    private var statusLine: String {
        guard !user.isGuest else { return tr("prf_not_signed_in") }
        // ponytail: Google is the only provider in 1.0.0 (FR-USER-01); read sign-in methods from getMe when more exist.
        return tr("prf_signed_in_with", ["method": tr("prf_method_google"), "email": user.email ?? ""])
    }
}

/// Guest sign-in card in the tray (DESIGN "Thẻ đăng nhập của Khách"): warning-container 45 % over white, warning
/// icon tile, the device-only explanation and "Đăng nhập bằng Google" inside the card.
struct GuestSignInCard: View {
    let onUpgrade: () -> Void

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Radius.card)
        VStack(alignment: .leading, spacing: Spacing.md) {
            HStack(alignment: .top, spacing: Spacing.md) {
                IconTile(Icon.warning, isWarning: true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(tr("prf_guest_warning")).typeStyle(.titleSmall).foregroundStyle(AppColor.onSurface)
                    Text(tr("prf_guest_warning_body")).typeStyle(.bodySmall).foregroundStyle(AppColor.onSurfaceVariant)
                }
            }
            .accessibilityElement(children: .combine)
            GoogleButton(tr("prf_guest_sign_in_google"), action: onUpgrade)
        }
        .padding(Spacing.lg)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background { shape.fill(AppColor.card).overlay(shape.fill(AppColor.guestCard)) }
        .cardOutline()
    }
}

/// Appearance switch on the title row: phone = system, sun = light, moon = dark (DESIGN "Giao diện").
struct ThemeSegment: View {
    let selection: ThemePreference
    let onSelect: (ThemePreference) -> Void

    var body: some View {
        let themes = ThemePreference.allCases
        IconSegmentedControl(
            options: themes.map { IconSegmentedControl.Option(icon: Self.icon($0), accessibilityLabel: Self.label($0)) },
            selection: Binding(
                get: { themes.firstIndex(of: selection) ?? 0 },
                set: { onSelect(themes[$0]) }
            )
        )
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

#Preview("Profile & guest card") {
    VStack(spacing: Spacing.md) {
        ProfileHeader(user: SettingsPreviewData.minh) {}
        ProfileHeader(user: SettingsPreviewData.huy) {}
        GuestSignInCard {}
        ThemeSegment(selection: .dark) { _ in }
    }
    .padding()
    .background(AppColor.headerBand)
}
