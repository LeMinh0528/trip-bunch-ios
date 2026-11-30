import CoreModel
import SwiftUI
import TripDomain

/// Public entry of FeatureMembers: SCR-015 (tab body), SCR-016 (join), SCR-031 (scan / paste link).
public enum MembersRoute: Hashable, Sendable {
    /// Members tab body, embedded under the SCR-028 band.
    case tab(TripID)
    case join(token: String)
    case scan
    case pasteLink
}

/// Data of the full-screen QR (DS `QrCodeScreen`) shown by the App.
public struct InviteQrPayload: Hashable, Sendable {
    public let url: URL
    public let tripTitle: String
    public let icon: TripIconKey
    public let color: TripColorKey
    public let dates: String?
}

public struct MembersDependencies: Sendable {
    let members: any MembersRepository
    let observeTripMembers: ObserveTripMembersUseCase
    let connectivity: any Connectivity
    let inviteLinks: InviteLinkParser
    let addPlaceholder: AddPlaceholderUseCase
    let setNickname: SetNicknameUseCase
    let removeMember: RemoveMemberUseCase
    let unassignMember: UnassignMemberUseCase
    let mergePlaceholder: MergePlaceholderUseCase
    let approveRequest: ApproveJoinRequestUseCase
    let rejectRequest: RejectJoinRequestUseCase
    let getJoinLink: GetJoinLinkUseCase
    let previewJoin: PreviewJoinUseCase
    let sendJoinRequest: SendJoinRequestUseCase
    let cancelJoinRequest: CancelJoinRequestUseCase

    public init(
        members: any MembersRepository, observeTripMembers: ObserveTripMembersUseCase,
        connectivity: any Connectivity, inviteLinks: InviteLinkParser, addPlaceholder: AddPlaceholderUseCase, setNickname: SetNicknameUseCase, removeMember: RemoveMemberUseCase,
        unassignMember: UnassignMemberUseCase, mergePlaceholder: MergePlaceholderUseCase,
        approveRequest: ApproveJoinRequestUseCase, rejectRequest: RejectJoinRequestUseCase,
        getJoinLink: GetJoinLinkUseCase, previewJoin: PreviewJoinUseCase, sendJoinRequest: SendJoinRequestUseCase,
        cancelJoinRequest: CancelJoinRequestUseCase
    ) {
        self.members = members
        self.observeTripMembers = observeTripMembers
        self.connectivity = connectivity
        self.inviteLinks = inviteLinks
        self.addPlaceholder = addPlaceholder
        self.setNickname = setNickname
        self.removeMember = removeMember
        self.unassignMember = unassignMember
        self.mergePlaceholder = mergePlaceholder
        self.approveRequest = approveRequest
        self.rejectRequest = rejectRequest
        self.getJoinLink = getJoinLink
        self.previewJoin = previewJoin
        self.sendJoinRequest = sendJoinRequest
        self.cancelJoinRequest = cancelJoinRequest
    }
}

/// Every navigation leaving FeatureMembers; the App owns stacks and modals.
/// `openScan` / `openPasteLink` from SCR-031 must *replace* the current route (Back always returns Home).
public struct MembersNavigation {
    let showQr: (InviteQrPayload) -> Void
    let openBalance: (TripID, MemberID) -> Void
    /// Already a member / approved → SCR-028, tab Chi phí.
    let openTrip: (TripID) -> Void
    /// Valid invite token read by SCR-031 → SCR-016 (replacing SCR-031).
    let openJoin: (String) -> Void
    let openScan: () -> Void
    let openPasteLink: () -> Void
    let goHome: () -> Void
    let close: () -> Void

    public init(
        showQr: @escaping (InviteQrPayload) -> Void, openBalance: @escaping (TripID, MemberID) -> Void,
        openTrip: @escaping (TripID) -> Void, openJoin: @escaping (String) -> Void, openScan: @escaping () -> Void,
        openPasteLink: @escaping () -> Void, goHome: @escaping () -> Void, close: @escaping () -> Void
    ) {
        self.showQr = showQr
        self.openBalance = openBalance
        self.openTrip = openTrip
        self.openJoin = openJoin
        self.openScan = openScan
        self.openPasteLink = openPasteLink
        self.goHome = goHome
        self.close = close
    }
}

@MainActor @ViewBuilder
public func membersView(_ route: MembersRoute, dependencies d: MembersDependencies, navigation: MembersNavigation) -> some View {
    switch route {
    case .tab(let tripId):
        MembersView(
            viewModel: MembersViewModel(
                tripId: tripId, observeTripMembers: d.observeTripMembers, members: d.members,
                connectivity: d.connectivity, addPlaceholder: d.addPlaceholder, setNickname: d.setNickname,
                removeMember: d.removeMember, unassignMember: d.unassignMember, mergePlaceholder: d.mergePlaceholder,
                approveRequest: d.approveRequest, rejectRequest: d.rejectRequest, getJoinLink: d.getJoinLink
            ),
            navigation: navigation
        )
    case .join(let token):
        JoinTripView(
            viewModel: JoinTripViewModel(
                token: token, connectivity: d.connectivity, previewJoin: d.previewJoin, sendJoinRequest: d.sendJoinRequest,
                cancelJoinRequest: d.cancelJoinRequest
            ),
            navigation: navigation
        )
    case .scan:
        JoinScanView(
            viewModel: JoinScanViewModel(connectivity: d.connectivity, inviteLinks: d.inviteLinks, camera: .system),
            navigation: navigation
        )
    case .pasteLink:
        JoinLinkView(viewModel: JoinLinkViewModel(connectivity: d.connectivity, inviteLinks: d.inviteLinks), navigation: navigation)
    }
}
