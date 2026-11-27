import AVFoundation
import CoreImage
import CoreModel
import DesignSystem
import Foundation
import TripDomain

@MainActor
final class JoinScanViewModel: ObservableObject {
    @Published private(set) var state = JoinScanUiState()
    let effects = EffectQueue<JoinScanUiEffect>()
    private let connectivity: any Connectivity
    private let inviteLinks: InviteLinkParser
    private var lastRejected: (text: String, at: Date)?

    init(connectivity: any Connectivity, inviteLinks: InviteLinkParser) {
        self.connectivity = connectivity
        self.inviteLinks = inviteLinks
    }

    func observe() async {
        for await isOnline in connectivity.observeIsOnline() { state.isOnline = isOnline }
    }

    func send(_ intent: JoinScanIntent) {
        switch intent {
        case .appeared: Task { await checkCamera() }
        case .toggleTorch: toggleTorch()
        case .qrRead(let text): handle(text)
        case .imagePicked(let data):
            // Decoded on device, never stored or sent (SCR-031 §2).
            guard let text = Self.qrTexts(in: data).first else {
                effects.send(.toast(tr("jsc_image_no_qr")))
                return
            }
            handle(text)
        case .pasteLink: effects.send(.openPasteLink)
        case .openSettings: effects.send(.openSettings)
        case .close: effects.send(.close)
        }
    }

    private func checkCamera() async {
        guard let device = AVCaptureDevice.default(for: .video) else {
            state.camera = .noCamera
            return
        }
        state.hasTorch = device.hasTorch
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized: state.camera = .ready
        case .notDetermined:
            state.camera = await AVCaptureDevice.requestAccess(for: .video) ? .ready : .permissionDenied
        default: state.camera = .permissionDenied
        }
    }

    private func toggleTorch() {
        guard let device = AVCaptureDevice.default(for: .video), device.hasTorch else { return }
        do {
            try device.lockForConfiguration()
            device.torchMode = state.torchOn ? .off : .on
            device.unlockForConfiguration()
            state.torchOn.toggle()
        } catch {
            effects.send(.toast(tr("jsc_err_torch")))
        }
    }

    /// A QR must be exactly an invite link (§1.3 rule 3); other QRs toast once per 3 s and scanning continues.
    private func handle(_ raw: String) {
        let text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.contains(where: \.isWhitespace), let token = inviteLinks.token(in: text) else {
            if lastRejected?.text != text || Date().timeIntervalSince(lastRejected?.at ?? .distantPast) > 3 {
                lastRejected = (text, Date())
                effects.send(.toast(tr("jsc_not_invite_qr")))
            }
            return
        }
        guard state.isOnline else {
            effects.send(.toast(tr("jsc_offline")))
            return
        }
        effects.send(.openJoin(token))
    }

    nonisolated static func qrTexts(in data: Data) -> [String] {
        guard let image = CIImage(data: data),
              let detector = CIDetector(ofType: CIDetectorTypeQRCode, context: nil,
                                        options: [CIDetectorAccuracy: CIDetectorAccuracyHigh]) else { return [] }
        return detector.features(in: image).compactMap { ($0 as? CIQRCodeFeature)?.messageString }
    }
}
