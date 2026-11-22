import DesignSystem
import SwiftUI
import UIKit

/// SCR-031 "Quét mã QR" entry (full-screen camera route).
struct JoinScanView: View {
    @StateObject private var viewModel: JoinScanViewModel
    let navigation: MembersNavigation
    @State private var toast: SnackbarMessage?
    @Environment(\.openURL) private var openURL

    init(viewModel: @autoclosure @escaping () -> JoinScanViewModel, navigation: MembersNavigation) {
        _viewModel = StateObject(wrappedValue: viewModel())
        self.navigation = navigation
    }

    var body: some View {
        JoinScanScreen(state: viewModel.state, onIntent: viewModel.send)
            .snackbar($toast)
            .onAppear { viewModel.send(.appeared) }
            .task { await viewModel.observe() }
            .task {
                for await effect in viewModel.effects.stream() {
                    switch effect {
                    case .toast(let text): toast = SnackbarMessage(text)
                    case .openJoin(let token): navigation.openJoin(token)
                    case .openPasteLink: navigation.openPasteLink()
                    case .close: navigation.close()
                    case .openSettings:
                        if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                    }
                }
            }
    }
}

/// Stateless SCR-031 scan route.
struct JoinScanScreen: View {
    let state: JoinScanUiState
    let onIntent: (JoinScanIntent) -> Void

    var body: some View {
        switch state.camera {
        case .checking, .ready: camera
        case .permissionDenied, .noCamera: permission
        }
    }

    private var camera: some View {
        ZStack {
            CameraSurface { onIntent(.qrRead($0)) }
            ScanWindow()
            VStack(spacing: Spacing.lg) {
                topBar(onDark: true)
                Spacer()
                VStack(spacing: Spacing.xs) {
                    Text(tr("jsc_hint_title")).typeStyle(.bodyStrong)
                    Text(tr("jsc_hint_body")).typeStyle(.caption)
                }
                .foregroundStyle(Color.white)
                .multilineTextAlignment(.center)
                HStack(spacing: Spacing.sm) {
                    ImagePickButton { onIntent(.imagePicked($0)) }
                    Button { onIntent(.pasteLink) } label: {
                        Label(tr("jsc_paste_link"), systemImage: Icon.link)
                            .typeStyle(.bodyStrong)
                            .frame(maxWidth: .infinity, minHeight: TouchTarget.minimum)
                            .foregroundStyle(Color.white)
                            .background(Color.white.opacity(0.16), in: RoundedRectangle(cornerRadius: Radius.md))
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(Spacing.lg)
        }
        .preferredColorScheme(.dark)
    }

    private var permission: some View {
        VStack(spacing: 0) {
            topBar(onDark: false).padding(.horizontal, Spacing.lg)
            Spacer()
            EmptyState(
                illustration: Illustration(Icon.cameraOff, satellites: [Icon.qr, Icon.link]),
                title: tr("jsc_permission_title"), message: tr("jsc_permission_body")
            ) {
                if state.camera == .permissionDenied {
                    PrimaryButton(tr("jsc_open_settings"), icon: Icon.settings) { onIntent(.openSettings) }
                }
                GhostButton(tr("jsc_paste_link"), icon: Icon.link) { onIntent(.pasteLink) }
            }
            Spacer()
        }
        .background(AppColor.background)
    }

    private func topBar(onDark: Bool) -> some View {
        HStack {
            Button { onIntent(.close) } label: {
                Image(systemName: Icon.close).frame(minWidth: TouchTarget.minimum, minHeight: TouchTarget.minimum)
            }
            .accessibilityLabel(tr("jsc_close"))
            Spacer()
            Text(tr("jsc_title")).typeStyle(.title).accessibilityAddTraits(.isHeader)
            Spacer()
            if onDark && state.hasTorch {
                Button { onIntent(.toggleTorch) } label: {
                    Image(systemName: state.torchOn ? Icon.torchOff : Icon.torch)
                        .frame(minWidth: TouchTarget.minimum, minHeight: TouchTarget.minimum)
                }
                .accessibilityLabel(tr(state.torchOn ? "jsc_torch_off" : "jsc_torch_on"))
            } else {
                Color.clear.frame(width: TouchTarget.minimum, height: TouchTarget.minimum)
            }
        }
        .foregroundStyle(onDark ? Color.white : AppColor.onSurface)
    }
}

#Preview("Camera") { JoinScanScreen(state: JoinScanUiState(camera: .ready, hasTorch: true), onIntent: { _ in }) }
#Preview("Permission denied") { JoinScanScreen(state: JoinScanUiState(camera: .permissionDenied), onIntent: { _ in }) }
#Preview("No camera") { JoinScanScreen(state: JoinScanUiState(camera: .noCamera), onIntent: { _ in }) }
