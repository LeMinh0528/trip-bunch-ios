import AVFoundation

/// The back camera as the scanner needs it, so the ViewModel never touches AVFoundation (platform values are injected).
struct CameraDevice: Sendable {
    enum Access: Sendable, Equatable { case granted(hasTorch: Bool), denied, noCamera }

    /// Asks for camera access the first time.
    var requestAccess: @MainActor @Sendable () async -> Access
    /// Throws when the device refuses the torch change.
    var setTorch: @MainActor @Sendable (_ on: Bool) throws -> Void

    static let system = CameraDevice(
        requestAccess: {
            guard let device = AVCaptureDevice.default(for: .video) else { return .noCamera }
            let hasTorch = device.hasTorch
            switch AVCaptureDevice.authorizationStatus(for: .video) {
            case .authorized: return .granted(hasTorch: hasTorch)
            case .notDetermined:
                return await AVCaptureDevice.requestAccess(for: .video) ? .granted(hasTorch: hasTorch) : .denied
            default: return .denied
            }
        },
        setTorch: { on in
            guard let device = AVCaptureDevice.default(for: .video), device.hasTorch else { return }
            try device.lockForConfiguration()
            device.torchMode = on ? .on : .off
            device.unlockForConfiguration()
        }
    )
}
