import CoreModel
import Foundation
import TripDomain

enum JoinPhase: Equatable {
    case loading
    case choose
    case pending(JoinRequest)
    case rejected(JoinRequest)
    /// 410 / 404 / malformed token (SCR-016 §1.1).
    case invalidLink
    case loadError(offline: Bool)
}

struct JoinTripUiState: Equatable {
    var phase: JoinPhase = .loading
    var preview: JoinPreview?
    var selected: MemberID?
    var newName = ""
    var newNameError: String?
    var isSubmitting = false
    var isOnline = true

    var ownerName: String { preview?.ownerName ?? "" }

    var canSend: Bool {
        guard isOnline, !isSubmitting, newNameError == nil else { return false }
        return selected != nil || TripRules.isValidMemberName(newName)
    }
}

enum JoinTripIntent: Sendable {
    case retry
    case refresh
    case select(MemberID)
    case newNameChanged(String)
    case submit
    case cancelRequest
    case resend
    case close
    case goHome
    case scanAnother
}

enum JoinTripUiEffect: Sendable {
    case snackbar(String, retry: JoinTripIntent?)
    /// E4 rule snackbar (PLACEHOLDER_TAKEN: the name was just claimed by someone else).
    case rule(title: String, message: String)
    case openTrip(TripID)
    case close
    case goHome
    case scan
}

/// SRS SCR-016 §1.1: tokens are 22 chars of [A-Za-z0-9_-]; malformed → "Link không còn hiệu lực" without calling the API.
/// TODO(domain): move next to `InviteLinkParser` in TripDomain.
enum JoinTokenFormat {
    static func isValid(_ token: String) -> Bool {
        token.count == 22 && token.unicodeScalars.allSatisfy {
            CharacterSet.alphanumerics.contains($0) && $0.isASCII || $0 == "_" || $0 == "-"
        }
    }
}
