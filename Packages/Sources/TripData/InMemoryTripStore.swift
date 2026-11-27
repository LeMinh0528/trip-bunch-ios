import CoreModel
import Foundation
import Sync
import TripDomain

/// In-memory trips, members, join requests and fx rates. ponytail: placeholder until API + GRDB.
actor InMemoryTripStore: TripRepository, MembersRepository, JoinRepository {
    private let trips: Broadcast<[Trip]>
    private let members = Broadcast(TripSeed.members())
    private let requests = Broadcast(TripSeed.joinRequests())
    private let rates = Broadcast(TripSeed.fxRates())
    private let outbox: PlaceholderOutbox
    private let webBaseURL: URL

    init(outbox: PlaceholderOutbox, webBaseURL: URL) {
        self.outbox = outbox
        self.webBaseURL = webBaseURL
        trips = Broadcast(TripSeed.trips(webBaseURL: webBaseURL))
        syncMemberPreviews()
    }

    /// Server fills `member_count` / `member_preview` on every `Trip`; here they are derived from the member list.
    // TODO(api): read Trip.member_count / Trip.member_preview from GET /v1/trips
    private nonisolated func syncMemberPreviews() {
        let all = members.current
        trips.update { list in
            for index in list.indices {
                let active = (all[list[index].id] ?? []).filter(\.isActive)
                    .sorted { ($0.role == .owner ? 0 : 1) < ($1.role == .owner ? 0 : 1) }
                list[index].memberCount = max(active.count, 1)
                list[index].memberPreview = active.prefix(3).map {
                    MemberPreview(id: $0.id, displayName: $0.displayName, isPlaceholder: $0.isPlaceholder)
                }
            }
        }
    }

    // MARK: TripRepository

    nonisolated func observeTrips() -> AsyncStream<[Trip]> { trips.stream() }

    nonisolated func observeTrip(_ id: TripID) -> AsyncStream<Trip?> {
        trips.stream().mapStream { $0.first { $0.id == id } }.removeDuplicates()
    }

    func refresh() async throws {
        // TODO(api): listTrips
        await simulatedLatency()
    }

    func createTrip(_ draft: TripDraft) async throws -> Trip {
        // TODO(api): createTrip
        await simulatedLatency()
        let tripId = TripID.make()
        let me = MemberID.make()
        let trip = Trip(
            id: tripId, title: draft.title, description: draft.description, icon: draft.icon, color: draft.color,
            startDate: draft.startDate, endDate: draft.endDate,
            destinationName: draft.destinationName.isEmpty ? nil : draft.destinationName, timezone: draft.timezone,
            baseCurrency: draft.baseCurrency, status: .planning, archivedAt: nil, myMemberId: me, myRole: .owner,
            isFavorite: false, favoritedAt: nil, joinURL: webBaseURL.appending(path: "i/\(tripId.rawValue.prefix(22))"),
            hasExpenses: false, version: 1
        )
        trips.update { $0.insert(trip, at: 0) }
        updateMembers { all in
            all[tripId] = [TripMember(id: me, tripId: tripId, userId: PlaceholderSeed.me, displayName: PlaceholderSeed.meName,
                                      role: .owner, isMe: true)]
                + draft.placeholderNames.map {
                    TripMember(id: .make(), tripId: tripId, userId: nil, displayName: $0, role: .participant)
                }
        }
        return trip
    }

    func updateTrip(_ id: TripID, _ draft: TripDraft) async throws -> [String] {
        // TODO(api): updateTrip (response lists places moved to the Wishlist)
        await simulatedLatency()
        try mutate(id) { trip in
            trip.title = draft.title
            trip.description = draft.description
            trip.icon = draft.icon
            trip.color = draft.color
            trip.startDate = draft.startDate
            trip.endDate = draft.endDate
            trip.destinationName = draft.destinationName.isEmpty ? nil : draft.destinationName
            if !trip.hasExpenses { trip.baseCurrency = draft.baseCurrency }
        }
        return []
    }

    func setFavorite(_ id: TripID, isFavorite: Bool) async throws {
        // TODO(api): favoriteTrip / unfavoriteTrip via the outbox (offline-capable)
        let title = trips.current.first { $0.id == id }?.title ?? ""
        try mutate(id) { trip in
            trip.isFavorite = isFavorite
            trip.favoritedAt = isFavorite ? Date() : nil
        }
        outbox.enqueue(tripId: id, entity: .tripFavorite, entityId: id.rawValue, label: title, operation: .update)
    }

    func transition(_ id: TripID, _ transition: TripTransition) async throws {
        // TODO(api): startTrip / endTrip / reopenTrip
        await simulatedLatency()
        try mutate(id) { trip in
            switch transition {
            case .start:
                trip.status = .ongoing
                if trip.startDate == nil { trip.startDate = trip.today() }
            case .end: trip.status = .settling
            case .reopen: trip.status = .ongoing
            }
        }
    }

    func setArchived(_ id: TripID, archived: Bool) async throws {
        // TODO(api): archiveTrip / unarchiveTrip
        await simulatedLatency()
        try mutate(id) { $0.archivedAt = archived ? Date() : nil }
    }

    func deleteTrip(_ id: TripID) async throws {
        // TODO(api): deleteTrip
        await simulatedLatency()
        trips.update { $0.removeAll { $0.id == id } }
    }

    func leaveTrip(_ id: TripID) async throws {
        // TODO(api): leaveTrip (409 MEMBER_HAS_BALANCE)
        await simulatedLatency()
        trips.update { $0.removeAll { $0.id == id } }
    }

    func transferOwner(_ id: TripID, to member: MemberID) async throws {
        // TODO(api): transferOwner
        await simulatedLatency()
        try mutate(id) { $0.myRole = .participant }
        updateMembers { all in
            all[id] = all[id]?.map { item in
                var copy = item
                copy.role = item.id == member ? .owner : .participant
                return copy
            }
        }
    }

    nonisolated func observeFxRates(_ id: TripID) -> AsyncStream<[FxRate]> {
        rates.stream().mapStream { $0[id] ?? [] }.removeDuplicates()
    }

    func setFxRate(_ id: TripID, currency: CurrencyCode, rate: DecimalNumber) async throws {
        // TODO(api): updateTripFxRates
        await simulatedLatency()
        rates.update { all in
            var list = all[id] ?? []
            if let index = list.firstIndex(where: { $0.currency == currency }) {
                list[index].rateToBase = rate
            } else {
                list.append(FxRate(currency: currency, rateToBase: rate))
            }
            all[id] = list
        }
    }

    func fetchJoinLink(_ id: TripID) async throws -> URL {
        // TODO(api): getJoinLink
        await simulatedLatency()
        let url = webBaseURL.appending(path: "i/\(id.rawValue.replacingOccurrences(of: "-", with: ""))")
        try mutate(id) { $0.joinURL = url }
        return url
    }

    private func mutate(_ id: TripID, _ change: (inout Trip) -> Void) throws {
        try trips.update { list in
            guard let index = list.firstIndex(where: { $0.id == id }) else { throw AppError(.notFound) }
            change(&list[index])
            list[index].version += 1
        }
    }

    // MARK: MembersRepository

    nonisolated func observeMembers(_ tripId: TripID) -> AsyncStream<[TripMember]> {
        members.stream().mapStream { $0[tripId] ?? [] }.removeDuplicates()
    }

    nonisolated func observeJoinRequests(_ tripId: TripID) -> AsyncStream<[JoinRequest]> {
        requests.stream().mapStream { $0.filter { $0.tripId == tripId && $0.status == .pending } }.removeDuplicates()
    }

    func refreshJoinRequests(_ tripId: TripID) async throws {
        // TODO(api): listJoinRequests (status=pending)
        await simulatedLatency()
    }

    func addPlaceholder(_ tripId: TripID, name: String) async throws {
        // TODO(api): addPlaceholder
        await simulatedLatency()
        updateMembers { $0[tripId, default: []].append(
            TripMember(id: .make(), tripId: tripId, userId: nil, displayName: name, role: .participant)
        ) }
    }

    func setNickname(_ tripId: TripID, member: MemberID, nickname: String) async throws {
        // TODO(api): updateMember
        await simulatedLatency()
        updateMember(tripId, member) { $0.displayName = nickname }
    }

    func removeMember(_ tripId: TripID, member: MemberID) async throws {
        // TODO(api): removeMember (409 MEMBER_HAS_BALANCE → AppError(.memberHasBalance, details: ["amount": …]))
        await simulatedLatency()
        updateMember(tripId, member) { $0.leftAt = Date() }
    }

    func unassign(_ tripId: TripID, member: MemberID) async throws {
        // TODO(api): unassignMember
        await simulatedLatency()
        updateMember(tripId, member) { item in
            item.userId = nil
            item.claimedAt = nil
        }
    }

    func mergePlaceholder(_ tripId: TripID, placeholder: MemberID, into member: MemberID) async throws {
        // TODO(api): mergePlaceholder
        await simulatedLatency()
        updateMember(tripId, placeholder) { $0.leftAt = Date() }
    }

    func approve(_ request: JoinRequestID) async throws {
        // TODO(api): approveJoinRequest
        await simulatedLatency()
        guard let item = requests.current.first(where: { $0.id == request }) else { throw AppError(.invalidTransition) }
        requests.update { list in list.removeAll { $0.id == request } }
        if let claim = item.claimMemberId {
            updateMember(item.tripId, claim) { member in
                member.userId = UserID.make()
                member.claimedAt = Date()
            }
        } else {
            updateMembers { $0[item.tripId, default: []].append(TripMember(
                id: .make(), tripId: item.tripId, userId: .make(), displayName: item.newDisplayName ?? item.requesterName,
                role: .participant, claimedAt: Date()
            )) }
        }
    }

    func reject(_ request: JoinRequestID) async throws {
        // TODO(api): rejectJoinRequest
        await simulatedLatency()
        requests.update { list in list.removeAll { $0.id == request } }
    }

    private func updateMembers(_ body: (inout [TripID: [TripMember]]) -> Void) {
        members.update(body)
        syncMemberPreviews()
    }

    private func updateMember(_ tripId: TripID, _ id: MemberID, _ change: (inout TripMember) -> Void) {
        updateMembers { all in
            guard var list = all[tripId], let index = list.firstIndex(where: { $0.id == id }) else { return }
            change(&list[index])
            all[tripId] = list
        }
    }

    // MARK: JoinRepository

    func preview(token: String) async throws -> JoinPreview {
        // TODO(api): previewJoin (410 → AppError(.gone))
        await simulatedLatency()
        guard token.count >= 8, !token.lowercased().hasPrefix("expired") else { throw AppError(.gone) }
        var preview = TripSeed.preview(token: token)
        if let mine = requests.current.first(where: { $0.tripId == preview.tripId }) {
            preview = JoinPreview(
                token: token, tripId: preview.tripId, tripTitle: preview.tripTitle, icon: preview.icon, color: preview.color,
                startDate: preview.startDate, endDate: preview.endDate, ownerName: preview.ownerName,
                memberNames: preview.memberNames, unclaimedPlaceholders: preview.unclaimedPlaceholders,
                myRequest: mine, alreadyMember: false
            )
        }
        return preview
    }

    func sendRequest(token: String, claimMemberId: MemberID?, newDisplayName: String?) async throws -> JoinRequest {
        // TODO(api): createJoinRequest
        await simulatedLatency()
        let preview = TripSeed.preview(token: token)
        let request = JoinRequest(
            id: .make(), tripId: preview.tripId, requesterName: PlaceholderSeed.meName, claimMemberId: claimMemberId,
            claimName: preview.unclaimedPlaceholders.first { $0.id == claimMemberId }?.displayName,
            newDisplayName: newDisplayName, createdAt: Date(), status: .pending
        )
        requests.update { $0.append(request) }
        return request
    }

    func cancelRequest(_ id: JoinRequestID) async throws {
        // TODO(api): cancelJoinRequest
        await simulatedLatency()
        requests.update { list in list.removeAll { $0.id == id } }
    }
}

/// Builder: one in-memory store behind the three trip-domain repositories.
public func makeTripData(outbox: PlaceholderOutbox, webBaseURL: URL) -> (
    trips: any TripRepository, members: any MembersRepository, join: any JoinRepository
) {
    let store = InMemoryTripStore(outbox: outbox, webBaseURL: webBaseURL)
    return (store, store, store)
}
