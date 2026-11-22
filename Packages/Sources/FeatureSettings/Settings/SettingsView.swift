import CoreModel
import DesignSystem
import SwiftUI
import UIKit
import UserDomain

/// SCR-024 entry (root of the "Cài đặt" tab).
struct SettingsView: View {
    @StateObject private var viewModel: SettingsViewModel
    private let navigation: SettingsNavigation
    @State private var snackbar: SnackbarMessage?
    @Environment(\.openURL) private var openURL

    init(viewModel: @autoclosure @escaping () -> SettingsViewModel, navigation: SettingsNavigation) {
        _viewModel = StateObject(wrappedValue: viewModel())
        self.navigation = navigation
    }

    var body: some View {
        SettingsScreen(state: viewModel.state, onIntent: viewModel.send)
            .snackbar($snackbar)
            .task { await viewModel.observe() }
            .task {
                for await effect in viewModel.effects.stream() { await handle(effect) }
            }
    }

    private func handle(_ effect: SettingsUiEffect) async {
        switch effect {
        case .openURL(let url): openURL(url)
        case .openAppSettings:
            if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
        case .openUpgrade: navigation.openUpgrade()
        case .composeSupportMail(let url, let address):
            // No mail app → copy the address instead (AC-14).
            let opened = await UIApplication.shared.open(url)
            guard !opened else { return }
            UIPasteboard.general.string = address
            snackbar = SnackbarMessage(tr("prf_support_email_copied"))
        case .error(let text, let retry):
            snackbar = SnackbarMessage(text, style: .error, actionTitle: tr("action_retry")) { viewModel.send(retry) }
        }
    }
}

struct SettingsScreen: View {
    let state: SettingsUiState
    let onIntent: (SettingsIntent) -> Void

    var body: some View {
        VStack(spacing: 0) {
            BrandHeader(tr("nav_settings")) {
                EmptyView()
            } bottom: {
                if let user = state.user {
                    ProfileHeader(user: user, onEditName: { onIntent(.editNameTapped) }, onUpgrade: { onIntent(.upgradeTapped) })
                }
            }
            if let user = state.user {
                ScreenBody {
                    GeneralSection(state: state, user: user, onIntent: onIntent)
                    AccountSection(state: state, onIntent: onIntent)
                    SupportSection(email: state.supportEmail) { onIntent(.supportTapped) }
                    Text(tr("prf_app_version", ["version": state.appVersion, "build": state.buildNumber]))
                        .typeStyle(.caption)
                        .foregroundStyle(AppColor.onSurfaceMuted)
                        .frame(maxWidth: .infinity)
                        .padding(.top, Spacing.md)
                }
            } else {
                LoadingState()
                Spacer()
            }
        }
        .background(AppColor.background)
        .hidesNavigationBar()
        .modifier(SettingsDialogs(state: state, onIntent: onIntent))
    }
}

private struct GeneralSection: View {
    let state: SettingsUiState
    let user: User
    let onIntent: (SettingsIntent) -> Void

    var body: some View {
        SectionHeader(tr("prf_section_general"))
        GroupedSection {
            Button { onIntent(.languageTapped) } label: {
                ListRow(title: tr("prf_language"), value: Self.languageName, leadingIcon: Icon.language, showsChevron: true)
            }
            .buttonStyle(.plain)
            RowDivider()
            Button { onIntent(.currencyTapped) } label: {
                ListRow(title: tr("prf_default_currency"), value: user.defaultCurrency.rawValue, leadingIcon: Icon.wallet,
                        showsChevron: true)
            }
            .buttonStyle(.plain)
            .disabled(!state.isOnline || state.busy != nil)
        }
        GroupedSection {
            HStack(spacing: Spacing.md) {
                IconTile(Icon.theme)
                Text(tr("prf_theme")).typeStyle(.body)
                Spacer()
                ThemeSegment(selection: state.theme) { onIntent(.themePicked($0)) }
            }
            .frame(minHeight: TouchTarget.row)
        }
        if !state.isOnline { OfflineNote(tr("prf_error_offline")) }
    }

    /// Name of the app language in itself ("Tiếng Việt", "English").
    static var languageName: String {
        let code = Locale.current.language.languageCode?.identifier ?? "vi"
        return Locale.current.localizedString(forLanguageCode: code)?.capitalized(with: .current) ?? code
    }
}

private struct SupportSection: View {
    let email: String
    let onTap: () -> Void

    var body: some View {
        SectionHeader(tr("prf_section_support"))
        GroupedSection {
            Button(action: onTap) {
                ListRow(title: tr("prf_contact_support"), subtitle: email, leadingIcon: Icon.mail, showsChevron: true)
            }
            .buttonStyle(.plain)
        }
    }
}

#Preview("Signed in") { SettingsScreen(state: SettingsPreviewData.signedIn, onIntent: { _ in }) }
#Preview("Guest") { SettingsScreen(state: SettingsPreviewData.guest, onIntent: { _ in }) }
#Preview("Offline") { SettingsScreen(state: SettingsPreviewData.offline, onIntent: { _ in }) }
#Preview("Export ready") { SettingsScreen(state: SettingsPreviewData.exportReady, onIntent: { _ in }) }
#Preview("Export failed") { SettingsScreen(state: SettingsPreviewData.exportFailed, onIntent: { _ in }) }
#Preview("Loading") { SettingsScreen(state: SettingsPreviewData.loading, onIntent: { _ in }) }
#Preview("Guest delete") { SettingsScreen(state: SettingsPreviewData.guestDelete, onIntent: { _ in }) }
