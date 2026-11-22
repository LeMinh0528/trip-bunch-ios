import Foundation

struct JoinScanUiState: Equatable {
    enum Camera: Equatable { case checking, ready, permissionDenied, noCamera }

    var camera: Camera = .checking
    var hasTorch = false
    var torchOn = false
    var isOnline = true
}

enum JoinScanIntent: Sendable {
    case appeared
    case toggleTorch
    /// Text of a QR read by the camera or found in a picked image.
    case qrRead(String)
    case imagePicked(Data)
    case pasteLink
    case openSettings
    case close
}

enum JoinScanUiEffect: Sendable {
    case toast(String)
    case openJoin(String)
    case openPasteLink
    case openSettings
    case close
}
