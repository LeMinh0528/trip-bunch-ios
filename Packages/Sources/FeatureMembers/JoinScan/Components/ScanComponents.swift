import DesignSystem
import PhotosUI
import SwiftUI

/// Live camera surface. Draws the dark feed placeholder only.
/// TODO(setup): host an AVCaptureSession with AVCaptureMetadataOutput (`.qr`) in a UIViewRepresentable and call
/// `onRead` for every decoded string (light haptic on a valid invite). Needs `NSCameraUsageDescription` = jsc_camera_usage.
struct CameraSurface: View {
    let onRead: (String) -> Void

    var body: some View {
        Color.black.ignoresSafeArea().accessibilityHidden(true)
    }
}

/// Rounded scan window with a dimmed surround (decorative).
struct ScanWindow: View {
    var body: some View {
        GeometryReader { proxy in
            let side = min(proxy.size.width, proxy.size.height) * 0.7
            ZStack {
                Color.black.opacity(0.55)
                    .mask {
                        Rectangle()
                            .overlay(RoundedRectangle(cornerRadius: Radius.lg).frame(width: side, height: side).blendMode(.destinationOut))
                            .compositingGroup()
                    }
                RoundedRectangle(cornerRadius: Radius.lg)
                    .stroke(Color.white, lineWidth: 3)
                    .frame(width: side, height: side)
            }
        }
        .accessibilityHidden(true)
    }
}

/// PhotosPicker's label closure is nonisolated `@Sendable`, so the label is its own view.
private struct PickImageLabel: View {
    var body: some View {
        Label(tr("jsc_pick_image"), systemImage: Icon.photos)
            .typeStyle(.bodyStrong)
            .frame(maxWidth: .infinity, minHeight: TouchTarget.minimum)
            .foregroundStyle(Color.white)
            .background(Color.white.opacity(0.16), in: RoundedRectangle(cornerRadius: Radius.md))
    }
}

/// "Chọn ảnh": system photo picker (no library permission needed); hands the image data back.
struct ImagePickButton: View {
    let onPicked: (Data) -> Void
    @State private var item: PhotosPickerItem?

    var body: some View {
        PhotosPicker(selection: $item, matching: .images) { PickImageLabel() }
        .onChange(of: item) { newItem in
            guard let newItem else { return }
            Task {
                if let data = try? await newItem.loadTransferable(type: Data.self) { onPicked(data) }
                item = nil
            }
        }
    }
}

#Preview("Scan window") {
    ZStack {
        CameraSurface(onRead: { _ in })
        ScanWindow()
    }
}
