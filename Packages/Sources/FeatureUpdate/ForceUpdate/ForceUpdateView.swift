import DesignSystem
import SwiftUI
import UIKit

/// SCR-030 entry: owns the ViewModel, consumes effects.
struct ForceUpdateView: View {
    @StateObject private var viewModel: ForceUpdateViewModel

    init(viewModel: @autoclosure @escaping () -> ForceUpdateViewModel) {
        _viewModel = StateObject(wrappedValue: viewModel())
    }

    var body: some View {
        ForceUpdateScreen(state: viewModel.state, onIntent: viewModel.send)
            .task {
                for await effect in viewModel.effects.stream() {
                    switch effect {
                    case .openStore(let url):
                        if !(await UIApplication.shared.open(url)) { viewModel.send(.storeOpenFailed) }
                    }
                }
            }
    }
}

/// Stateless screen: renders `state`, reports taps through `onIntent`.
struct ForceUpdateScreen: View {
    let state: ForceUpdateUiState
    let onIntent: (ForceUpdateIntent) -> Void

    var body: some View {
        VStack(spacing: 0) {
            Spacer()
            ForceUpdateMessage()
            Spacer()
            StickyFooter {
                if state.storeErrorVisible {
                    Banner(tr("upd_err_store", ["store": tr("upd_store_name_ios")]), style: .danger)
                }
                PrimaryButton(tr("upd_button")) { onIntent(.updateTapped) }
            }
        }
        .background(AppColor.surface.ignoresSafeArea())
        .interactiveDismissDisabled()
    }
}

private struct ForceUpdateMessage: View {
    var body: some View {
        VStack(spacing: Spacing.md) {
            AppLogo()
            Text(tr("upd_title")).typeStyle(.headlineMedium).foregroundStyle(AppColor.onSurface).accessibilityAddTraits(.isHeader)
            Text(tr("upd_body")).typeStyle(.bodyMedium).foregroundStyle(AppColor.onSurfaceVariant)
        }
        .multilineTextAlignment(.center)
        .padding(.horizontal, Spacing.xl)
    }
}

#Preview("Content") {
    ForceUpdateScreen(state: PreviewData.content, onIntent: { _ in })
}

#Preview("Store error") {
    ForceUpdateScreen(state: PreviewData.storeError, onIntent: { _ in })
}
