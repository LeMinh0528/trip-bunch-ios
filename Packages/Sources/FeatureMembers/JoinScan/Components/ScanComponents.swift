import AVFoundation
import DesignSystem
import PhotosUI
import SwiftUI

/// Live back-camera feed decoding QR codes (shown once access is granted); every decoded string goes to `onRead`.
struct CameraSurface: View {
    let onRead: (String) -> Void
    @State private var scanner = QrScanner()

    var body: some View {
        CameraPreview(session: scanner.session)
            .background(Color.black)
            .ignoresSafeArea()
            .accessibilityHidden(true)
            .task {
                scanner.start()
                for await text in scanner.codes() { onRead(text) }
            }
            .onDisappear { scanner.stop() }
    }
}

/// AVCaptureSession + metadata output (`.qr`). `@unchecked Sendable`: the session and the continuation are only
/// touched on `queue` (AVFoundation's threading rule); codes leave through an AsyncStream.
private final class QrScanner: NSObject, AVCaptureMetadataOutputObjectsDelegate, @unchecked Sendable {
    let session = AVCaptureSession()
    private let queue = DispatchQueue(label: "com.capybanana.tripbunch.qr-scanner")
    private var continuation: AsyncStream<String>.Continuation?

    /// A fresh stream per appearance (an AsyncStream ends with the task that iterated it).
    func codes() -> AsyncStream<String> {
        AsyncStream(bufferingPolicy: .bufferingNewest(1)) { continuation in
            queue.async { [self] in self.continuation = continuation }
        }
    }

    func start() {
        queue.async { [self] in
            if session.inputs.isEmpty { configure() }
            if !session.isRunning { session.startRunning() }
        }
    }

    func stop() {
        queue.async { [self] in session.stopRunning() }
    }

    private func configure() {
        guard let device = AVCaptureDevice.default(for: .video), let input = try? AVCaptureDeviceInput(device: device),
              session.canAddInput(input) else { return }
        session.addInput(input)
        let output = AVCaptureMetadataOutput()
        guard session.canAddOutput(output) else { return }
        session.addOutput(output)
        output.setMetadataObjectsDelegate(self, queue: queue)
        output.metadataObjectTypes = [.qr]
    }

    func metadataOutput(
        _ output: AVCaptureMetadataOutput, didOutput metadataObjects: [AVMetadataObject], from connection: AVCaptureConnection
    ) {
        for case let code as AVMetadataMachineReadableCodeObject in metadataObjects {
            if let text = code.stringValue { continuation?.yield(text) }
        }
    }
}

/// Preview layer filling the view.
private struct CameraPreview: UIViewRepresentable {
    let session: AVCaptureSession

    func makeUIView(context: Context) -> PreviewView {
        let view = PreviewView()
        view.previewLayer?.session = session
        view.previewLayer?.videoGravity = .resizeAspectFill
        return view
    }

    func updateUIView(_ view: PreviewView, context: Context) {}

    final class PreviewView: UIView {
        override class var layerClass: AnyClass { AVCaptureVideoPreviewLayer.self }
        var previewLayer: AVCaptureVideoPreviewLayer? { layer as? AVCaptureVideoPreviewLayer }
    }
}

/// Rounded scan window with a dimmed surround (decorative).
struct ScanWindow: View {
    var body: some View {
        GeometryReader { proxy in
            let side = min(proxy.size.width, proxy.size.height) * 0.7
            ZStack {
                AppColor.scrim.opacity(0.55)
                    .mask {
                        Rectangle()
                            .overlay(RoundedRectangle(cornerRadius: Radius.lg).frame(width: side, height: side).blendMode(.destinationOut))
                            .compositingGroup()
                    }
                RoundedRectangle(cornerRadius: Radius.lg)
                    .stroke(AppColor.onSurface, lineWidth: 3)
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
            .typeStyle(.labelLarge)
            .frame(maxWidth: .infinity, minHeight: ComponentSize.buttonMedium)
            .foregroundStyle(AppColor.onSurface)
            .background(AppColor.onSurface.opacity(0.16), in: Capsule())
    }
}

/// "Chọn ảnh": system photo picker (no library permission needed); hands the image data back.
struct ImagePickButton: View {
    let onPicked: (Data) -> Void
    @State private var item: PhotosPickerItem?

    var body: some View {
        PhotosPicker(selection: $item, matching: .images) { PickImageLabel() }
        .task(id: item) {
            guard let item else { return }
            if let data = try? await item.loadTransferable(type: Data.self) { onPicked(data) }
            self.item = nil
        }
    }
}

#Preview("Scan window") {
    ZStack {
        CameraSurface(onRead: { _ in })
        ScanWindow()
    }
}
