import CoreModelUI
import DesignSystem
import SwiftUI

/// SCR-031 "Tham gia bằng link" entry (full-screen route, Back → Home).
struct JoinLinkView: View {
    @StateObject private var viewModel: JoinLinkViewModel
    let navigation: MembersNavigation

    init(viewModel: @autoclosure @escaping () -> JoinLinkViewModel, navigation: MembersNavigation) {
        _viewModel = StateObject(wrappedValue: viewModel())
        self.navigation = navigation
    }

    var body: some View {
        JoinLinkScreen(state: viewModel.state, onIntent: viewModel.send)
            // wireframe: back arrow (the route is a cover with no system back).
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    TopBarIconButton(Icon.back, accessibilityLabel: tr("action_back"), inToolbar: true) { navigation.close() }
                }
            }
            .task { await viewModel.observe() }
            .task {
                for await effect in viewModel.effects.stream() {
                    switch effect {
                    case .openJoin(let token): navigation.openJoin(token)
                    case .openScan: navigation.openScan()
                    }
                }
            }
    }
}

/// Stateless SCR-031 link route.
struct JoinLinkScreen: View {
    let state: JoinLinkUiState
    let onIntent: (JoinLinkIntent) -> Void

    var body: some View {
        VStack(spacing: 0) {
            ScreenBody {
                VStack(spacing: Spacing.md) {
                    Illustration(.pasteLink)
                    Text(tr("jsc_link_heading")).typeStyle(.titleLarge).accessibilityAddTraits(.isHeader)
                    Text(tr("jsc_link_body")).typeStyle(.bodySmall).foregroundStyle(AppColor.onSurfaceVariant)
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)
                InviteLinkField(
                    text: state.input, isValid: state.token != nil, showsError: state.showsError,
                    onChange: { onIntent(.inputChanged($0)) }, onPaste: { onIntent(.pasted($0)) },
                    onFocusLost: { onIntent(.focusLost) }, onClear: { onIntent(.clear) }
                )
                if state.showsOfflineNote { OfflineNote(tr("jsc_offline")) }
                HStack(spacing: Spacing.xs) {
                    Text(tr("jsc_link_have_qr")).typeStyle(.bodySmall).foregroundStyle(AppColor.onSurfaceVariant)
                    Button { onIntent(.openScan) } label: {
                        Label(tr("jsc_link_scan"), systemImage: Icon.scanQr).typeStyle(.labelLarge).foregroundStyle(AppColor.primary)
                    }
                    .buttonStyle(.plain)
                    .frame(minHeight: TouchTarget.minimum)
                }
                .frame(maxWidth: .infinity)
            }
            StickyFooter {
                PrimaryButton(tr("jsc_continue")) { onIntent(.continueTapped) }.disabled(!state.canContinue)
            }
        }
        .topBar(tr("jsc_link_title"))
    }
}

#Preview("Empty") { NavigationStack { JoinLinkScreen(state: JoinLinkUiState(), onIntent: { _ in }) } }
#Preview("Valid") {
    NavigationStack {
        JoinLinkScreen(state: JoinLinkUiState(input: "tripbunchapp.com/i/k3P9xQ2mZ7vT1bW4nR8yLq", token: "k3P9xQ2mZ7vT1bW4nR8yLq"), onIntent: { _ in })
    }
}
#Preview("Invalid") {
    NavigationStack { JoinLinkScreen(state: JoinLinkUiState(input: "facebook.com/groups/dalat", showsError: true), onIntent: { _ in }) }
}
#Preview("Offline") {
    NavigationStack {
        JoinLinkScreen(state: JoinLinkUiState(input: "tripbunchapp.com/i/k3P9xQ2mZ7vT1bW4nR8yLq", token: "k3P9xQ2mZ7vT1bW4nR8yLq",
                                              showsOfflineNote: true, isOnline: false), onIntent: { _ in })
    }
}
