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
                    case .openJoin(let token):
                        UIImpactFeedbackGenerator(style: .light).impactOccurred()  // read a valid invite (SCR-031)
                        navigation.openJoin(token)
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
            // The session starts only once access is granted (an input cannot be added before).
            if state.camera == .ready {
                CameraSurface { onIntent(.qrRead($0)) }
            } else {
                Color.black.ignoresSafeArea()
            }
            ScanWindow()
            VStack(spacing: Spacing.lg) {
                topBar(onDark: true)
                Spacer()
                VStack(spacing: Spacing.xs) {
                    Text(tr("jsc_hint_title")).typeStyle(.titleCard)
                    Text(tr("jsc_hint_body")).typeStyle(.bodyMedium)
                }
                // Forced dark scheme: on-surface is the light text over the camera feed.
                .foregroundStyle(AppColor.onSurface)
                .multilineTextAlignment(.center)
                HStack(spacing: Spacing.sm) {
                    ImagePickButton { onIntent(.imagePicked($0)) }
                    Button { onIntent(.pasteLink) } label: {
                        Label(tr("jsc_paste_link"), systemImage: Icon.link)
                            .typeStyle(.labelLarge)
                            .frame(maxWidth: .infinity, minHeight: ComponentSize.buttonMedium)
                            .foregroundStyle(AppColor.onSurface)
                            .background(AppColor.onSurface.opacity(0.16), in: Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(Spacing.lg)
        }
        // Local dark scheme only: `preferredColorScheme` leaked into the whole cover, so the permission state
        // (light band + tray in the wireframe) came out dark too.
        .environment(\.colorScheme, .dark)
    }

    private var permission: some View {
        VStack(spacing: 0) {
            topBar(onDark: false).padding(.horizontal, Spacing.xs).frame(minHeight: ComponentSize.topAppBar)
            VStack {
                Spacer()
                EmptyState(
                illustration: Illustration(.cameraDenied),
                title: tr("jsc_permission_title"), message: tr("jsc_permission_body")
            ) {
                if state.camera == .permissionDenied {
                    PrimaryButton(tr("jsc_open_settings"), icon: Icon.settings) { onIntent(.openSettings) }
                }
                GhostButton(tr("jsc_paste_link"), icon: Icon.link) { onIntent(.pasteLink) }
                }
                Spacer()
            }
            .contentTray()
        }
        .background(AppColor.headerBand.ignoresSafeArea())
    }

    private func topBar(onDark: Bool) -> some View {
        HStack {
            TopBarIconButton(Icon.close, accessibilityLabel: tr("jsc_close")) { onIntent(.close) }
            Text(tr("jsc_title")).typeStyle(.titleLarge).foregroundStyle(AppColor.onSurface).accessibilityAddTraits(.isHeader)
            Spacer()
            if onDark && state.hasTorch {
                IconButton(state.torchOn ? Icon.torchOff : Icon.torch, accessibilityLabel: tr(state.torchOn ? "jsc_torch_off" : "jsc_torch_on"),
                           isLeading: true) { onIntent(.toggleTorch) }
            } else {
                Color.clear.frame(width: ComponentSize.iconButton, height: ComponentSize.iconButton)
            }
        }
    }
}

#Preview("Camera") { JoinScanScreen(state: JoinScanUiState(camera: .ready, hasTorch: true), onIntent: { _ in }) }
#Preview("Permission denied") { JoinScanScreen(state: JoinScanUiState(camera: .permissionDenied), onIntent: { _ in }) }
#Preview("No camera") { JoinScanScreen(state: JoinScanUiState(camera: .noCamera), onIntent: { _ in }) }
