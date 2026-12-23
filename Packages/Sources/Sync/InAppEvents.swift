import CoreModel
import Foundation
internal import GRDB
internal import NetworkClient

/// Something another member just did, seen by a delta pull (wireframe 14): what the in-app banner shows.
/// Amounts are in the trip's base currency.
public struct InAppEvent: Sendable, Equatable {
    public enum Kind: Sendable, Equatable {
        /// A new message from someone else.
        case chat(senderId: MemberID, senderName: String, text: String)
        /// Someone else added an expense I pay or share in.
        case expenseCreated(expenseId: ExpenseID, actorName: String, title: String, amount: Money, myShare: Money)
        /// The Owner (not me) ended the trip; what the new settlement plan means for me.
        case tripEnded(ownerName: String, outcome: EndedOutcome)
        /// A settlement to me was marked paid.
        case paidToMe(fromName: String, amount: Money)
        case tripSettled
        /// The Owner (not me) archived the trip.
        case tripArchived(ownerName: String)
        /// Someone asked to join a trip I own: as a placeholder (`claimName`) or with a new name (`newName`).
        case joinRequested(requesterName: String, claimName: String?, newName: String?)
    }

    public enum EndedOutcome: Sendable, Equatable {
        case owe(name: String, amount: Money)
        case oweTotal(Money)
        case receive(Money)
        case clear
    }

    public let tripId: TripID
    public let tripTitle: String
    public let kind: Kind

    package init(tripId: TripID, tripTitle: String, kind: Kind) {
        self.tripId = tripId
        self.tripTitle = tripTitle
        self.kind = kind
    }
}

/// A transition seen while one change was applied; becomes an `InAppEvent` once the whole pull committed.
struct InAppTransition: Sendable {
    enum Kind: Sendable { case chat, expense, ended, paid, settled, archived }
    let kind: Kind
    let id: String
}

/// Compares the local row before and after a pulled change. Local writes already hold the values their echo brings
/// back, so only what someone else did is a transition.
enum InAppEvents {
    private static let tables: Set<String> = ["chat_messages", "expenses", "settlements", "trips"]

    /// The row `change` is about to overwrite (`before` nil = new row); nil when its entity never makes a banner.
    static func watch(_ change: Components.Schemas.ChangeItem, db: GRDB.Database) throws -> (table: String, before: Row?)? {
        let table = change.entity.rawValue // ChangeEntity = table name
        guard change.op == .upsert, tables.contains(table) else { return nil }
        return (table, try Row.fetchOne(db, sql: "SELECT * FROM \(table) WHERE id = ?", arguments: [change.id]))
    }

    static func transitions(_ change: Components.Schemas.ChangeItem, table: String, before: Row?, db: GRDB.Database) throws -> [InAppTransition] {
        guard let after = try Row.fetchOne(db, sql: "SELECT * FROM \(table) WHERE id = ?", arguments: [change.id]) else { return [] }
        let id = change.id
        switch table {
        case "chat_messages": return before == nil ? [InAppTransition(kind: .chat, id: id)] : []
        case "expenses": return before == nil ? [InAppTransition(kind: .expense, id: id)] : []
        case "settlements":
            let was: String? = before?["status"]
            let now: String? = after["status"]
            return was != "paid" && now == "paid" ? [InAppTransition(kind: .paid, id: id)] : []
        default: // trips
            guard let before else { return [] }
            let was: String? = before["status"]
            let now: String? = after["status"]
            let wasArchived: String? = before["archived_at"]
            let isArchived: String? = after["archived_at"]
            var found: [InAppTransition] = []
            if was == "ongoing", now == "settling" { found.append(InAppTransition(kind: .ended, id: id)) }
            if was != "settled", now == "settled" { found.append(InAppTransition(kind: .settled, id: id)) }
            if wasArchived == nil, isArchived != nil { found.append(InAppTransition(kind: .archived, id: id)) }
            return found
        }
    }

    /// The event to show, read after the pull committed; nil when it is mine, not about me, or already gone.
    static func event(_ transition: InAppTransition, tripId: String, db: GRDB.Database) throws -> InAppEvent? {
        guard let trip = try Row.fetchOne(
            db, sql: "SELECT title, my_member_id, my_role, base_currency FROM trips WHERE id = ?", arguments: [tripId]
        ) else { return nil }
        let me: String = trip["my_member_id"]
        let currency = CurrencyCode(trip["base_currency"] as String)
        let isOwner = (trip["my_role"] as String?) == "owner"
        func name(_ memberId: String) throws -> String {
            try String.fetchOne(db, sql: "SELECT display_name FROM trip_members WHERE id = ?", arguments: [memberId]) ?? ""
        }
        func ownerName() throws -> String {
            try String.fetchOne(db, sql: """
                SELECT display_name FROM trip_members WHERE trip_id = ? AND role = 'owner' AND left_at IS NULL
                """, arguments: [tripId]) ?? ""
        }

        let kind: InAppEvent.Kind
        switch transition.kind {
        case .chat:
            guard let row = try Row.fetchOne(
                db, sql: "SELECT sender_member_id, body FROM chat_messages WHERE id = ?", arguments: [transition.id]
            ) else { return nil }
            let sender: String = row["sender_member_id"]
            guard sender != me else { return nil }
            kind = .chat(senderId: MemberID(sender), senderName: try name(sender), text: row["body"])
        case .expense:
            guard let row = try Row.fetchOne(db, sql: """
                SELECT title, amount_base, created_by_member_id FROM expenses WHERE id = ? AND deleted_at IS NULL
                """, arguments: [transition.id]) else { return nil }
            let creator: String = row["created_by_member_id"]
            let args: StatementArguments = [transition.id, me]
            let paid = try Int64.fetchOne(db, sql: "SELECT amount_base FROM expense_payers WHERE expense_id = ? AND member_id = ?", arguments: args)
            let share = try Int64.fetchOne(db, sql: "SELECT amount_base FROM expense_splits WHERE expense_id = ? AND member_id = ?", arguments: args)
            guard creator != me, paid != nil || share != nil else { return nil }
            kind = .expenseCreated(
                expenseId: ExpenseID(transition.id), actorName: try name(creator), title: row["title"],
                amount: Money(row["amount_base"], currency), myShare: Money(share ?? 0, currency)
            )
        case .ended:
            guard !isOwner else { return nil }
            let open = try Row.fetchAll(db, sql: """
                SELECT from_member_id, to_member_id, amount FROM settlements WHERE trip_id = ? AND status = 'pending'
                AND plan_round = (SELECT MAX(plan_round) FROM settlements WHERE trip_id = ?)
                """, arguments: [tripId, tripId])
            let owe = open.filter { ($0["from_member_id"] as String) == me }
            let receive = open.filter { ($0["to_member_id"] as String) == me }.reduce(Int64(0)) { $0 + ($1["amount"] as Int64) }
            let outcome: InAppEvent.EndedOutcome
            if owe.count == 1 {
                outcome = .owe(name: try name(owe[0]["to_member_id"]), amount: Money(owe[0]["amount"], currency))
            } else if owe.count > 1 {
                outcome = .oweTotal(Money(owe.reduce(Int64(0)) { $0 + ($1["amount"] as Int64) }, currency))
            } else if receive > 0 {
                outcome = .receive(Money(receive, currency))
            } else {
                outcome = .clear
            }
            kind = .tripEnded(ownerName: try ownerName(), outcome: outcome)
        case .paid:
            guard let row = try Row.fetchOne(db, sql: """
                SELECT from_member_id, amount FROM settlements WHERE id = ? AND to_member_id = ? AND status = 'paid'
                """, arguments: [transition.id, me]) else { return nil }
            kind = .paidToMe(fromName: try name(row["from_member_id"]), amount: Money(row["amount"], currency))
        case .settled:
            kind = .tripSettled
        case .archived:
            guard !isOwner else { return nil }
            kind = .tripArchived(ownerName: try ownerName())
        }
        return InAppEvent(tripId: TripID(tripId), tripTitle: trip["title"], kind: kind)
    }
}
