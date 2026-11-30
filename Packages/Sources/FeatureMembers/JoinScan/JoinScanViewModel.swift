import CoreImage
import CoreModel
import Foundation
import Presentation
import TripDomain

@MainActor
final class JoinScanViewModel: ObservableObject {
    @Published private(set) var state = JoinScanUiState()
    let effects = EffectQueue<JoinScanUiEffect>()
    private let connectivity: any Connectivity
    private let inviteLinks: InviteLinkParser
    private let camera: CameraDevice
    private var lastRejected: (text: String, at: Date)?

    init(connectivity: any Connectivity, inviteLinks: InviteLinkParser, camera: CameraDevice) {
        self.connectivity = connectivity
        self.inviteLinks = inviteLinks
        self.camera = camera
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
        switch await camera.requestAccess() {
        case .granted(let hasTorch):
            state.hasTorch = hasTorch
            state.camera = .ready
        case .denied: state.camera = .permissionDenied
        case .noCamera: state.camera = .noCamera
        }
    }

    private func toggleTorch() {
        guard state.hasTorch else { return }
        do {
            try camera.setTorch(!state.torchOn)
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
