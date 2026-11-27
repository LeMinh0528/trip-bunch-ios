import AppComposition
import CoreModel
import FeatureAuth
import FeatureExpense
import FeatureHistory
import FeatureItinerary
import FeatureMembers
import FeatureSettings
import FeatureSync
import FeatureTrips
import SwiftUI
import Sync

/// Cross-feature navigation: every feature only calls closures; this decides push vs present.
extension AppNavigator {
    func authNavigation(_ router: Router) -> AuthNavigation {
        AuthNavigation(
            openSignIn: { router.push(.auth(.signIn(.signIn))) },
            // The root switches to the main UI when the session appears; an upgrade sheet just closes.
            finished: { router.parent?.dismissModal() },
            close: { router.close() }
        )
    }

    func tripsNavigation(_ router: Router) -> TripsNavigation {
        TripsNavigation(
            openTrip: { router.push(.trips(.detail($0))) },
            openCreateTrip: { router.present(.trips(.form(.create))) },
            openEditTrip: { router.present(.trips(.form(.edit($0)))) },
            openCalendar: { router.push(.trips(.calendar)) },
            openJoinScan: { router.present(.members(.scan)) },
            openJoinLink: { router.present(.members(.pasteLink)) },
            openUpgrade: { router.present(.auth(.signIn(.upgrade))) },
            openHistory: { router.push(.history(.history($0))) },
            openTripSettings: { router.push(.trips(.settings($0))) },
            openSyncStatus: { router.push(.sync(.status(focusTrip: $0))) },
            openMyBalance: { router.push(.expense(.balance($0, $1))) },
            tripCreated: { router.pushOnBase(.trips(.detail($0, showCreatedDialog: true))) },
            close: { router.close() },
            tripRemoved: { router.popBaseToRoot() }
        )
    }

    func itineraryNavigation(_ router: Router) -> ItineraryNavigation {
        ItineraryNavigation(
            open: { route in
                switch route {
                case .addItem, .editItem: router.present(.itinerary(route))
                // ponytail: back to the trip's itinerary tab; the requested day is not preselected yet.
                case .tab(let tripId, _): showTrip(tripId, tab: .itinerary, from: router)
                case .place, .wishlist: router.push(.itinerary(route))
                }
            },
            openDayBudget: { router.present(.expense(.plannedBudget($0, dayId: $1))) },
            openTripEdit: { router.present(.trips(.form(.edit($0))), onDismiss: $1) },
            openSyncStatus: { router.push(.sync(.status(focusTrip: $0))) },
            close: { router.close() }
        )
    }

    func expenseNavigation(_ router: Router) -> ExpenseNavigation {
        ExpenseNavigation(
            openForm: { router.present(.expense(.form($0, expenseId: $1, prefill: $2))) },
            openDetail: { router.push(.expense(.detail($0, $1))) },
            openStats: { router.push(.expense(.stats($0))) },
            openBalance: { router.push(.expense(.balance($0, $1))) },
            openSyncStatus: { router.push(.sync(.status(focusTrip: $0))) },
            openBudgetItem: { router.present(.itinerary(.editItem($0, $1))) },
            close: { router.close() }
        )
    }

    func membersNavigation(_ router: Router) -> MembersNavigation {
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

    func historyNavigation(_ router: Router) -> HistoryNavigation {
        HistoryNavigation(
            openExpense: { router.push(.expense(.detail($0, ExpenseID($1)))) },
            openSettlements: { showTrip($0, tab: .expenses, from: router) },
            openMembers: { showTrip($0, tab: .members, from: router) },
            openPlace: { router.push(.itinerary(.place($0, PlaceID($1)))) }
        )
    }

    func syncNavigation(_ router: Router) -> SyncNavigation {
        let retry = RetrySyncItemUseCase(repository: container.outbox)
        return SyncNavigation(editItem: { item in
            let tripId = item.tripId
            // ponytail: the edited draft is re-queued when the form closes; the real engine replaces the rejected row.
            let requeue: @MainActor () -> Void = { Task { try? await retry(item.id) } }
            switch item.entity {
            case .expense: router.present(.expense(.form(tripId, expenseId: ExpenseID(item.entityId), prefill: nil)), onDismiss: requeue)
            case .place: router.present(.itinerary(.editItem(tripId, PlaceID(item.entityId))), onDismiss: requeue)
            case .placeVote, .tripFavorite: break
            }
        })
    }

    var settingsNavigation: SettingsNavigation {
        SettingsNavigation(openUpgrade: { app.settingsRouter.present(.auth(.signIn(.upgrade))) })
    }
}
