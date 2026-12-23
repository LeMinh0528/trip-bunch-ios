import CoreModel
import Database
import Foundation
import GRDB
import NetworkClient
import Sync
import TripDomain

/// Trips, members and fx rates: GRDB is the source of truth for reads (offline too); the server fills it through
/// delta pull (`SyncEngine` + `TripSyncHandler`) and the 2xx responses of the online-only writes below. Only the
/// favourite is written offline (outbox, FR-TRIP-18). Join requests stay in memory: Owner only, online only.
actor TripStore: TripRepository, MembersRepository, JoinRepository {
    private let api: APIClient
    private let database: AppDatabase
    private let sync: SyncEngine
    /// false until the first `listTrips` of this launch: an empty DB shows the loading state, not "no trips".
    private let listed = Broadcast(false)
    private let requests = Broadcast([TripID: [JoinRequest]]())

    init(api: APIClient, database: AppDatabase, sync: SyncEngine) {
        self.api = api
        self.database = database
        self.sync = sync
        Task { [weak self] in
            for await change in sync.joinRequestChanged.stream() {
                guard let change else { continue }
                await self?.joinRequestChanged(TripID(change.tripId), JoinRequestID(change.requestId))
            }
        }
    }

    /// Realtime said a request of my trip changed: reload the pending list (Members tab, badge) and banner a new one.
    private func joinRequestChanged(_ tripId: TripID, _ requestId: JoinRequestID) async {
        let known = requests.current[tripId]?.contains { $0.id == requestId } ?? false
        guard (try? await refreshJoinRequests(tripId)) != nil, !known,
              let request = requests.current[tripId]?.first(where: { $0.id == requestId }),
              let trip = try? await localTrip(tripId) else { return }
        sync.emit(InAppEvent(tripId: tripId, tripTitle: trip.title, kind: .joinRequested(
            requesterName: request.requesterName, claimName: request.claimName, newName: request.newDisplayName
        )))
    }

    // MARK: TripRepository

    nonisolated func observeTrips() -> AsyncStream<[Trip]> {
        let rows = database.observe { db in
            let spent = try TripRow.withExpenses(db)
            return try TripRow.filter(sql: "deleted_at IS NULL").order(sql: "created_at DESC").fetchAll(db)
                .map { $0.domain(hasExpenses: spent.contains($0.id)) }
        }
        return combineLatest(rows, listed.stream()).compactMapStream { trips, listed in
            listed || !trips.isEmpty ? trips : nil
        }.removeDuplicates()
    }

    /// Fetches the trip when it is not local yet (deep link, just joined), then pulls its changes; nil = not reachable
    /// (removed, no access), which the detail screen shows as removed.
    nonisolated func observeTrip(_ id: TripID) -> AsyncStream<Trip?> {
        streamAfterLoading(
            { store in
                try? await store.loadTripIfMissing(id)
                await store.sync.pull(id.rawValue)
            },
            database.observe { db in
                try TripRow.fetchOne(db, key: id.rawValue)?.domain(hasExpenses: TripRow.withExpenses(db).contains(id.rawValue))
            }
        )
    }

    /// Every trip of the user (archived too); trips the server no longer lists are removed locally (FR-SYNC-08).
    func refresh() async throws {
        var all: [Components.Schemas.Trip] = []
        for archived in [false, true] {
            var cursor: String?
            repeat {
                let page = try await api.call {
                    try await $0.listTrips(query: .init(archived: archived, cursor: cursor, limit: 200)).ok.body.json
                }
                all += page.items
                cursor = page.nextCursor
            } while cursor != nil
        }
        let serverIds = Set(all.map(\.id))
        try await database.writer.write { [all] db in
            for trip in all { try TripLocal.save(trip, force: false, db: db) }
            for local in try String.fetchAll(db, sql: "SELECT id FROM trips") where !serverIds.contains(local) {
                try TripLocal.remove(local, db: db)
            }
        }
        listed.send(true)
    }

    func createTrip(_ draft: TripDraft) async throws -> Trip {
        let body = Components.Schemas.TripCreate(
            id: TripID.make().rawValue, title: draft.title, description: draft.description,
            icon: Self.apiIcon(draft.icon), baseCurrency: draft.baseCurrency.rawValue,
            color: .init(value1: Self.apiColor(draft.color)),
            startDate: draft.startDate?.description, endDate: draft.endDate?.description,
            destinationName: draft.destinationName.isEmpty ? nil : draft.destinationName, timezone: draft.timezone,
            placeholders: draft.placeholderNames.isEmpty ? nil : draft.placeholderNames
        )
        let created = try await api.call { client -> Components.Schemas.TripCreated in
            switch try await client.createTrip(body: .json(body)) {
            case .created(let response): try response.body.json
            case .ok(let response): try response.body.json // replay of the same id
            default: throw AppError(.server)
            }
        }
        return try await database.writer.write { db in
            try TripLocal.save(created.trip, force: true, db: db)
            try db.execute(sql: "UPDATE trips SET join_url = ? WHERE id = ?", arguments: [created.joinLink.url, created.trip.id])
            for member in created.members { try TripLocal.saveMember(member, force: true, db: db) }
            guard let row = try TripRow.fetchOne(db, key: created.trip.id) else { throw AppError(.server) }
            return row.domain
        }
    }

    /// Places moved to the Wishlist are named by the itinerary store after its pull (`UpdateTripUseCase`), so this returns [].
    /// Cleared optional fields go out as JSON `null` (`ExplicitNulls`); the generated `TripUpdate` would omit them.
    func updateTrip(_ id: TripID, _ draft: TripDraft) async throws -> [String] {
        let current = try await localTrip(id)
        let body = Components.Schemas.TripUpdate(
            version: current.version, title: draft.title, description: draft.description,
            icon: Self.apiIcon(draft.icon), color: Self.apiColor(draft.color),
            startDate: draft.startDate.map { .init(value1: $0.description) },
            endDate: draft.endDate.map { .init(value1: $0.description) },
            destinationName: draft.destinationName.isEmpty ? nil : draft.destinationName,
            baseCurrency: draft.baseCurrency == current.baseCurrency ? nil : draft.baseCurrency.rawValue
        )
        var cleared: Set<String> = []
        if draft.startDate == nil { cleared.insert("start_date") }
        if draft.endDate == nil { cleared.insert("end_date") }
        if draft.destinationName.isEmpty { cleared.insert("destination_name") }
        let updated = try await reloadingOnConflict(id) { [api, cleared] in
            try await ExplicitNulls.$keys.withValue(cleared) {
                try await api.call { try await $0.updateTrip(path: .init(tripId: id.rawValue), body: .json(body)).ok.body.json }
            }
        }
        try await database.writer.write { try TripLocal.save(updated.value1, force: true, db: $0) }
        return []
    }

    /// Offline-capable (FR-TRIP-18): local row + outbox row in one transaction, sent by `SyncEngine`.
    func setFavorite(_ id: TripID, isFavorite: Bool) async throws {
        try await database.writer.write { db in
            guard var row = try TripRow.fetchOne(db, key: id.rawValue) else { throw AppError(.notFound) }
            row.isFavorite = isFavorite
            row.favoritedAt = isFavorite ? (row.favoritedAt ?? Date()) : nil
            try row.update(db)
            try PendingMutation.enqueue(
                db, tripId: id.rawValue, entity: .tripFavorite, entityId: id.rawValue, op: .update,
                payload: ["is_favorite": isFavorite], label: row.title
            )
        }
        sync.kick(id.rawValue)
    }

    func transition(_ id: TripID, _ transition: TripTransition) async throws {
        let path = id.rawValue
        let trip = try await api.call { client -> Components.Schemas.Trip in
            switch transition {
            case .start: try await client.startTrip(path: .init(tripId: path)).ok.body.json
            case .end: try await client.endTrip(path: .init(tripId: path)).ok.body.json
            case .reopen: try await client.reopenTrip(path: .init(tripId: path)).ok.body.json
            }
        }
        try await database.writer.write { try TripLocal.save(trip, force: true, db: $0) }
        // /end creates the settlement plan, /reopen cancels it (FR-SET-10, FR-TRIP-05): pull them now.
        if transition != .start { await sync.pull(path) }
    }

    func setArchived(_ id: TripID, archived: Bool) async throws {
        let path = id.rawValue
        let trip = try await api.call { client -> Components.Schemas.Trip in
            if archived {
                try await client.archiveTrip(path: .init(tripId: path)).ok.body.json
            } else {
                try await client.unarchiveTrip(path: .init(tripId: path)).ok.body.json
            }
        }
        try await database.writer.write { try TripLocal.save(trip, force: true, db: $0) }
    }

    func setChatEnabled(_ id: TripID, enabled: Bool) async throws {
        let trip = try await api.call {
            try await $0.setTripChat(path: .init(tripId: id.rawValue), body: .json(.init(enabled: enabled))).ok.body.json
        }
        try await database.writer.write { try TripLocal.save(trip, force: true, db: $0) }
    }

    func deleteTrip(_ id: TripID) async throws {
        _ = try await api.call { try await $0.deleteTrip(path: .init(tripId: id.rawValue)).noContent }
        try await forget(id)
    }

    func leaveTrip(_ id: TripID) async throws {
        do {
            _ = try await api.call { try await $0.leaveTrip(path: .init(tripId: id.rawValue)).noContent }
        } catch {
            throw Self.balanceError(error)
        }
        try await forget(id)
    }

    func transferOwner(_ id: TripID, to member: MemberID) async throws {
        _ = try await api.call {
            try await $0.transferOwner(path: .init(tripId: id.rawValue), body: .json(.init(memberId: member.rawValue))).noContent
        }
        try await loadTrip(id)
        try await loadMembers(id)
    }

    /// ponytail: no reference rate (`GET /fx/reference`) yet; `FxRate.reference` stays nil.
    nonisolated func observeFxRates(_ id: TripID) -> AsyncStream<[FxRate]> {
        streamAfterLoading(
            { try? await $0.loadRates(id) },
            database.observe { db in
                try FxRateRow.filter(sql: "trip_id = ?", arguments: [id.rawValue]).order(sql: "currency").fetchAll(db)
                    .compactMap(\.domain)
            }
        )
    }

    func setFxRate(_ id: TripID, currency: CurrencyCode, rate: DecimalNumber) async throws {
        let body = Components.Schemas.TripFxRatesUpdate(items: [
            .init(currency: currency.rawValue, rateToBase: .init(value1: rate.description)),
        ])
        let saved = try await api.call {
            try await $0.updateTripFxRates(path: .init(tripId: id.rawValue), body: .json(body)).ok.body.json
        }
        try await database.writer.write { try TripLocal.replaceRates(id.rawValue, saved.items, db: $0) }
    }

    func fetchJoinLink(_ id: TripID) async throws -> URL {
        let link = try await api.call { try await $0.getJoinLink(path: .init(tripId: id.rawValue)).ok.body.json }
        guard let url = URL(string: link.url) else { throw AppError(.server) }
        try await database.writer.write { db in
            try db.execute(sql: "UPDATE trips SET join_url = ? WHERE id = ?", arguments: [link.url, id.rawValue])
        }
        return url
    }

    // MARK: MembersRepository

    nonisolated func observeMembers(_ tripId: TripID) -> AsyncStream<[TripMember]> {
        streamAfterLoading(
            { try? await $0.loadMembers(tripId) },
            database.observe { db in
                let me = try String.fetchOne(db, sql: "SELECT my_member_id FROM trips WHERE id = ?", arguments: [tripId.rawValue])
                return try MemberRow.filter(sql: "trip_id = ?", arguments: [tripId.rawValue]).order(sql: "joined_at")
                    .fetchAll(db).map { $0.domain(me: me) }
            }
        )
    }

    /// Pending requests are fetched for the Owner only (participants get 403 → empty).
    nonisolated func observeJoinRequests(_ tripId: TripID) -> AsyncStream<[JoinRequest]> {
        streamAfterLoading(
            { store in
                if (try? await store.localTrip(tripId))?.isOwner == true { try? await store.refreshJoinRequests(tripId) }
            },
            requests.stream().mapStream { $0[tripId] ?? [] }
        )
    }

    func refreshJoinRequests(_ tripId: TripID) async throws {
        let page = try await api.call {
            try await $0.listJoinRequests(path: .init(tripId: tripId.rawValue), query: .init(status: .pending)).ok.body.json
        }
        requests.update { $0[tripId] = page.items.map(Self.request) }
    }

    func addPlaceholder(_ tripId: TripID, name: String) async throws {
        let body = Components.Schemas.PlaceholderCreate(id: MemberID.make().rawValue, displayName: name)
        _ = try await api.call { client -> Components.Schemas.Member in
            switch try await client.addPlaceholder(path: .init(tripId: tripId.rawValue), body: .json(body)) {
            case .created(let response): try response.body.json
            case .ok(let response): try response.body.json
            default: throw AppError(.server)
            }
        }
        try await membersChanged(tripId)
    }

    /// Empty nickname = back to the account name (`nickname: null`).
    func setNickname(_ tripId: TripID, member: MemberID, nickname: String) async throws {
        var version = try await memberVersion(member)
        if version == nil {
            try await loadMembers(tripId)
            version = try await memberVersion(member)
        }
        let body = Components.Schemas.MemberUpdate(version: version ?? 1, nickname: nickname.isEmpty ? nil : nickname)
        try await reloadingOnConflict(tripId, members: true) { [api] in
            try await ExplicitNulls.$keys.withValue(nickname.isEmpty ? ["nickname"] : []) {
                _ = try await api.call {
                    try await $0.updateMember(path: .init(tripId: tripId.rawValue, memberId: member.rawValue), body: .json(body)).ok
                }
            }
        }
        try await membersChanged(tripId)
    }

    func removeMember(_ tripId: TripID, member: MemberID) async throws {
        do {
            _ = try await api.call {
                try await $0.removeMember(path: .init(tripId: tripId.rawValue, memberId: member.rawValue)).noContent
            }
        } catch {
            throw Self.balanceError(error)
        }
        try await membersChanged(tripId)
    }

    func unassign(_ tripId: TripID, member: MemberID) async throws {
        _ = try await api.call {
            try await $0.unassignMember(path: .init(tripId: tripId.rawValue, memberId: member.rawValue)).ok
        }
        try await membersChanged(tripId)
    }

    func mergePlaceholder(_ tripId: TripID, placeholder: MemberID, into member: MemberID) async throws {
        _ = try await api.call {
            try await $0.mergePlaceholder(
                path: .init(tripId: tripId.rawValue, memberId: placeholder.rawValue),
                body: .json(.init(userMemberId: member.rawValue))
            ).ok
        }
        try await membersChanged(tripId)
        await sync.pull(tripId.rawValue) // the merge rewrote expenses and settlements (BR-EXP-03, BR-SET-04)
    }

    func approve(_ request: JoinRequestID) async throws {
        _ = try await api.call { try await $0.approveJoinRequest(path: .init(requestId: request.rawValue)).ok }
        try await requestDecided(request)
    }

    func reject(_ request: JoinRequestID) async throws {
        _ = try await api.call { try await $0.rejectJoinRequest(path: .init(requestId: request.rawValue)).noContent }
        try await requestDecided(request)
    }

    // MARK: JoinRepository

    /// 410 JOIN_LINK_INVALID comes out as `AppError(.gone)` (APIClient error mapping).
    func preview(token: String) async throws -> JoinPreview {
        let preview = try await api.call { try await $0.previewJoin(path: .init(token: token)).ok.body.json }
        let tripId = TripID(preview.trip.id)
        let placeholders = preview.openPlaceholders.map {
            TripMember(id: MemberID($0.memberId), tripId: tripId, userId: nil, displayName: $0.displayName, role: .participant)
        }
        return JoinPreview(
            token: token, tripId: tripId, tripTitle: preview.trip.title,
            icon: TripIconKey(rawValue: preview.trip.icon.rawValue) ?? .plane,
            color: TripColorKey(rawValue: preview.trip.color.rawValue) ?? .blue,
            startDate: preview.trip.startDate.flatMap { localDate($0.value1) },
            endDate: preview.trip.endDate.flatMap { localDate($0.value1) },
            ownerName: preview.ownerName,
            // ponytail: the preview has no full member list; the new-name check sees the owner and open placeholders,
            // the server rejects any other duplicate with 422 (FR-MEM-04).
            memberNames: [preview.ownerName] + placeholders.map(\.displayName),
            unclaimedPlaceholders: placeholders,
            myRequest: preview.myRequest.map { Self.request($0.value1) }, alreadyMember: preview.isMember
        )
    }

    func sendRequest(token: String, claimMemberId: MemberID?, newDisplayName: String?) async throws -> JoinRequest {
        let body = Components.Schemas.JoinRequestCreate(claimMemberId: claimMemberId?.rawValue, displayName: newDisplayName)
        let request = try await api.call {
            try await $0.createJoinRequest(path: .init(token: token), body: .json(body)).created.body.json
        }
        return Self.request(request)
    }

    func cancelRequest(_ id: JoinRequestID) async throws {
        _ = try await api.call { try await $0.cancelJoinRequest(path: .init(requestId: id.rawValue)).noContent }
    }

    // MARK: Loading (online refresh of the local mirror)

    private func loadTrip(_ id: TripID) async throws {
        do {
            let trip = try await api.call { try await $0.getTrip(path: .init(tripId: id.rawValue)).ok.body.json }
            try await database.writer.write { try TripLocal.save(trip, force: false, db: $0) }
        } catch let error as AppError where error.code == .notFound || error.code == .forbidden {
            try await forget(id) // deleted, or no longer a member (FR-SYNC-08)
            throw error
        }
    }

    private func loadTripIfMissing(_ id: TripID) async throws {
        let local = try await database.writer.read { try TripRow.exists($0, key: id.rawValue) }
        if !local { try await loadTrip(id) }
    }

    /// The local trip, fetched when missing (writes need its version / owner flag).
    private func localTrip(_ id: TripID) async throws -> Trip {
        try await loadTripIfMissing(id)
        guard let row = try await database.writer.read({ try TripRow.fetchOne($0, key: id.rawValue) }) else {
            throw AppError(.notFound)
        }
        return row.domain
    }

    /// All members of the trip (left / merged ones too), replacing the local list.
    private func loadMembers(_ tripId: TripID) async throws {
        let page = try await api.call { try await $0.listMembers(path: .init(tripId: tripId.rawValue)).ok.body.json }
        try? await loadTripIfMissing(tripId) // `isMe` needs the trip's `me.member_id`
        try await database.writer.write { db in
            try MemberRow.filter(sql: "trip_id = ?", arguments: [tripId.rawValue]).deleteAll(db)
            for member in page.items { try TripLocal.saveMember(member, force: true, db: db) }
        }
    }

    private func loadRates(_ id: TripID) async throws {
        let saved = try await api.call { try await $0.getTripFxRates(path: .init(tripId: id.rawValue)).ok.body.json }
        try await database.writer.write { try TripLocal.replaceRates(id.rawValue, saved.items, db: $0) }
    }

    private func memberVersion(_ id: MemberID) async throws -> Int? {
        try await database.writer.read { try Int.fetchOne($0, sql: "SELECT version FROM trip_members WHERE id = ?", arguments: [id.rawValue]) }
    }

    /// Members changed: reload them and the trip (member_count / member_preview / roles).
    private func membersChanged(_ tripId: TripID) async throws {
        try await loadMembers(tripId)
        try? await loadTrip(tripId)
    }

    private func requestDecided(_ request: JoinRequestID) async throws {
        guard let tripId = requests.current.first(where: { $0.value.contains { $0.id == request } })?.key else { return }
        requests.update { $0[tripId]?.removeAll { $0.id == request } }
        try await membersChanged(tripId)
    }

    /// 409 VERSION_CONFLICT: someone else saved first. Reload so the screen shows the latest, then fail.
    @discardableResult
    private func reloadingOnConflict<T: Sendable>(
        _ tripId: TripID, members reloadMembers: Bool = false, _ body: @Sendable () async throws -> T
    ) async throws -> T {
        do {
            return try await body()
        } catch let error as AppError where error.code == .versionConflict {
            if reloadMembers { try? await loadMembers(tripId) } else { try? await loadTrip(tripId) }
            throw error
        }
    }

    private func forget(_ id: TripID) async throws {
        try await database.writer.write { try TripLocal.remove(id.rawValue, db: $0) }
        requests.update { $0[id] = nil }
    }

    /// Runs `load` once, then forwards `source`; the stream (and the load) stop with the observer.
    private nonisolated func streamAfterLoading<T: Sendable>(
        _ load: @escaping @Sendable (TripStore) async -> Void, _ source: AsyncStream<T>
    ) -> AsyncStream<T> where T: Equatable {
        AsyncStream(bufferingPolicy: .bufferingNewest(1)) { continuation in
            let task = Task {
                async let loading: Void = load(self) // local rows show while the server answers (offline-first)
                for await value in source.removeDuplicates() { continuation.yield(value) }
                await loading
                continuation.finish()
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }

    // MARK: Mapping

    private static func request(_ r: Components.Schemas.JoinRequest) -> JoinRequest {
        JoinRequest(
            id: JoinRequestID(r.id), tripId: TripID(r.tripId), requesterName: r.requesterName,
            claimMemberId: r.claimMemberId.map { MemberID($0.value1) }, claimName: r.placeholderName,
            newDisplayName: r.displayName, createdAt: r.createdAt,
            status: JoinRequest.Status(rawValue: r.status.rawValue) ?? .pending,
            isRejectedAsTaken: r.rejectReason == .placeholderTaken
        )
    }

    private static func apiIcon(_ icon: TripIconKey) -> Components.Schemas.TripIcon {
        Components.Schemas.TripIcon(rawValue: icon.rawValue) ?? .plane
    }

    private static func apiColor(_ color: TripColorKey) -> Components.Schemas.TripColor {
        Components.Schemas.TripColor(rawValue: color.rawValue) ?? .blue
    }

    /// 409 MEMBER_HAS_BALANCE details (`balance_minor`, `currency`) → what the dialogs show: `amount` (formatted, no
    /// sign) and who owes (`owed` = "true" / `direction` = "owed" when the member is owed money, SCR-015 / SCR-022).
    /// ponytail: Foundation currency format, not the app's MoneyFormat (that lives in CoreModelUI).
    private static func balanceError(_ error: any Error) -> any Error {
        guard let error = error as? AppError, error.code == .memberHasBalance,
              let minor = error.details["balance_minor"].flatMap({ Int64($0) }),
              let currency = error.details["currency"] else { return error }
        let format = NumberFormatter()
        format.numberStyle = .currency
        format.currencyCode = currency
        let major = Decimal(minor.magnitude) / pow(Decimal(10), format.maximumFractionDigits)
        let owed = minor > 0
        return AppError(.memberHasBalance, details: error.details.merging([
            "amount": format.string(from: major as NSDecimalNumber) ?? "\(major) \(currency)",
            "owed": owed ? "true" : "false",
            "direction": owed ? "owed" : "owes",
        ]) { _, new in new })
    }
}

/// Builder: one store behind the three trip-domain repositories, plus the handler `SyncEngine` needs for trips,
/// members, fx rates and the `trip_favorite` outbox entity.
package func makeTripSyncHandler() -> any SyncHandler { TripSyncHandler() }

package func makeTripData(api: APIClient, database: AppDatabase, sync: SyncEngine) -> (
    trips: any TripRepository, members: any MembersRepository, join: any JoinRepository
) {
    let store = TripStore(api: api, database: database, sync: sync)
    return (store, store, store)
}
