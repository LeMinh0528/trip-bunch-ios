import ChatDomain
import ExpenseDomain
import HistoryDomain
import ItineraryDomain
import SettlementDomain
import Sync
import TripDomain
import UserDomain

/// Every use case of the app, built here and nowhere else (ViewModels and feature dependency structs only receive them).
/// Use cases are stateless structs over the repositories, so each read builds a fresh one.
extension AppContainer {
    // MARK: User

    public var startGuest: StartGuestSessionUseCase { StartGuestSessionUseCase(auth: auth) }
    public var signIn: SignInWithGoogleUseCase { SignInWithGoogleUseCase(auth: auth, identity: identity) }
    public var upgradeGuest: UpgradeGuestUseCase { UpgradeGuestUseCase(auth: auth, identity: identity) }
    public var logout: LogoutUseCase { LogoutUseCase(auth: auth) }
    public var deleteAccount: DeleteAccountUseCase { DeleteAccountUseCase(auth: auth, identity: identity) }
    public var deleteGuestData: DeleteGuestDataUseCase { DeleteGuestDataUseCase(auth: auth) }
    public var updateDisplayName: UpdateDisplayNameUseCase { UpdateDisplayNameUseCase(users: user) }
    public var updateDefaultCurrency: UpdateDefaultCurrencyUseCase { UpdateDefaultCurrencyUseCase(users: user) }
    public var requestDataExport: RequestDataExportUseCase { RequestDataExportUseCase(users: user) }
    public var setTheme: SetThemeUseCase { SetThemeUseCase(users: user) }

    // MARK: Trip

    public var observeTripMembers: ObserveTripMembersUseCase { ObserveTripMembersUseCase(trips: trips, members: members) }
    public var observeTripList: ObserveTripListUseCase { ObserveTripListUseCase(trips: trips) }
    public var createTrip: CreateTripUseCase { CreateTripUseCase(trips: trips, days: tripDays) }
    public var updateTrip: UpdateTripUseCase { UpdateTripUseCase(trips: trips, days: tripDays) }
    public var previewDateChange: PreviewDateChangeUseCase { PreviewDateChangeUseCase(days: tripDays) }
    public var toggleFavorite: ToggleFavoriteUseCase { ToggleFavoriteUseCase(trips: trips) }
    public var changeTripStatus: ChangeTripStatusUseCase { ChangeTripStatusUseCase(trips: trips) }
    public var setTripArchived: SetTripArchivedUseCase { SetTripArchivedUseCase(trips: trips) }
    public var setTripChat: SetTripChatUseCase { SetTripChatUseCase(trips: trips) }
    public var deleteTrip: DeleteTripUseCase { DeleteTripUseCase(trips: trips) }
    public var leaveTrip: LeaveTripUseCase { LeaveTripUseCase(trips: trips) }
    public var transferOwner: TransferOwnerUseCase { TransferOwnerUseCase(trips: trips) }
    public var setFxRate: SetFxRateUseCase { SetFxRateUseCase(trips: trips) }
    public var getJoinLink: GetJoinLinkUseCase { GetJoinLinkUseCase(trips: trips) }

    // MARK: Members

    public var addPlaceholder: AddPlaceholderUseCase { AddPlaceholderUseCase(members: members) }
    public var setNickname: SetNicknameUseCase { SetNicknameUseCase(members: members) }
    public var removeMember: RemoveMemberUseCase { RemoveMemberUseCase(members: members) }
    public var unassignMember: UnassignMemberUseCase { UnassignMemberUseCase(members: members) }
    public var mergePlaceholder: MergePlaceholderUseCase { MergePlaceholderUseCase(members: members) }
    public var approveJoinRequest: ApproveJoinRequestUseCase { ApproveJoinRequestUseCase(members: members) }
    public var rejectJoinRequest: RejectJoinRequestUseCase { RejectJoinRequestUseCase(members: members) }
    public var previewJoin: PreviewJoinUseCase { PreviewJoinUseCase(join: join) }
    public var sendJoinRequest: SendJoinRequestUseCase { SendJoinRequestUseCase(join: join) }
    public var cancelJoinRequest: CancelJoinRequestUseCase { CancelJoinRequestUseCase(join: join) }

    // MARK: Itinerary

    public var observeItinerary: ObserveItineraryUseCase { ObserveItineraryUseCase(trips: trips, members: members, itinerary: itinerary) }
    public var observePlannedBudget: ObservePlannedBudgetUseCase { ObservePlannedBudgetUseCase(trips: trips, members: members, itinerary: itinerary) }
    public var savePlace: SavePlaceUseCase { SavePlaceUseCase(itinerary: itinerary) }
    public var deletePlace: DeletePlaceUseCase { DeletePlaceUseCase(itinerary: itinerary) }
    public var movePlace: MovePlaceUseCase { MovePlaceUseCase(itinerary: itinerary) }
    public var scheduleWishlistItems: ScheduleWishlistItemsUseCase { ScheduleWishlistItemsUseCase(itinerary: itinerary) }
    public var togglePlaceVote: TogglePlaceVoteUseCase { TogglePlaceVoteUseCase(itinerary: itinerary) }
    public var setPlaceLocation: SetPlaceLocationUseCase { SetPlaceLocationUseCase(itinerary: itinerary) }
    public var addTripDay: AddTripDayUseCase { AddTripDayUseCase(itinerary: itinerary) }

    // MARK: Expense

    public var saveExpense: SaveExpenseUseCase { SaveExpenseUseCase(expenses: expenses) }
    public var deleteExpense: DeleteExpenseUseCase { DeleteExpenseUseCase(expenses: expenses) }
    public var getExpenseRevisions: GetExpenseRevisionsUseCase { GetExpenseRevisionsUseCase(expenses: expenses) }
    public var getExpenseStats: GetExpenseStatsUseCase { GetExpenseStatsUseCase(expenses: expenses) }
    public var requestTripReport: RequestTripReportUseCase { RequestTripReportUseCase(expenses: expenses) }
    public var resolveDefaultFxRate: ResolveDefaultFxRateUseCase { ResolveDefaultFxRateUseCase(expenses: expenses) }
    public var getMySpending: GetMySpendingUseCase { GetMySpendingUseCase(expenses: expenses) }

    // MARK: Settlement

    public var observeBalances: ObserveBalancesUseCase { ObserveBalancesUseCase(trips: trips, members: members, expenses: expenses, settlements: settlements) }
    public var observeBalanceBreakdown: ObserveBalanceBreakdownUseCase { ObserveBalanceBreakdownUseCase(balances: observeBalances, members: members, expenses: expenses, settlements: settlements) }
    public var observeTripExpenses: ObserveTripExpensesUseCase { ObserveTripExpensesUseCase(tripMembers: observeTripMembers, expenses: expenses, balances: observeBalances) }
    public var markSettlementPaid: MarkSettlementPaidUseCase { MarkSettlementPaidUseCase(settlements: settlements) }
    public var unmarkSettlementPaid: UnmarkSettlementPaidUseCase { UnmarkSettlementPaidUseCase(settlements: settlements) }
    public var exportTripCsv: ExportTripCsvUseCase { ExportTripCsvUseCase() }

    // MARK: History

    public var loadHistory: LoadHistoryUseCase { LoadHistoryUseCase(history: history) }

    // MARK: Chat

    public var sendChatMessage: SendChatMessageUseCase { SendChatMessageUseCase(chat: chat) }

    // MARK: Sync

    public var observeSyncState: ObserveSyncStateUseCase { ObserveSyncStateUseCase(repository: outbox) }
    public var discardSyncItem: DiscardSyncItemUseCase { DiscardSyncItemUseCase(repository: outbox) }
    public var retrySyncItem: RetrySyncItemUseCase { RetrySyncItemUseCase(repository: outbox) }
}
