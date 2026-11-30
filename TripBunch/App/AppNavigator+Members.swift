import AppComposition
import FeatureMembers
import SwiftUI

/// FeatureMembers wired into the App: its dependencies from the container, its navigation closures, its route's view.
extension AppNavigator {
    func members(_ route: MembersRoute, router: Router) -> AnyView {
        AnyView(membersView(route, dependencies: membersDependencies, navigation: membersNavigation(router)))
    }

    private var membersDependencies: MembersDependencies {
        let c = container
        return MembersDependencies(
            members: c.members, observeTripMembers: c.observeTripMembers, connectivity: c.connectivity,
            inviteLinks: c.inviteLinks, addPlaceholder: c.addPlaceholder, setNickname: c.setNickname,
            removeMember: c.removeMember, unassignMember: c.unassignMember, mergePlaceholder: c.mergePlaceholder,
            approveRequest: c.approveJoinRequest, rejectRequest: c.rejectJoinRequest, getJoinLink: c.getJoinLink,
            previewJoin: c.previewJoin, sendJoinRequest: c.sendJoinRequest, cancelJoinRequest: c.cancelJoinRequest
        )
    }

    private func membersNavigation(_ router: Router) -> MembersNavigation {
        let inJoinFlow = router.parent != nil
        return MembersNavigation(
            showQr: { router.presentQr($0) },
            openBalance: { router.push(.expense(.balance($0, $1))) },
            openTrip: { showTrip($0, tab: .itinerary, from: router) },
            openJoin: { token in inJoinFlow ? router.replaceModal(with: .members(.join(token: token))) : router.present(.members(.join(token: token))) },
            openScan: { inJoinFlow ? router.replaceModal(with: .members(.scan)) : router.present(.members(.scan)) },
            openPasteLink: { inJoinFlow ? router.replaceModal(with: .members(.pasteLink)) : router.present(.members(.pasteLink)) },
            goHome: {
                router.popBaseToRoot()
                app.selectedTab = .home
            },
            close: { router.close() }
        )
    }
}
