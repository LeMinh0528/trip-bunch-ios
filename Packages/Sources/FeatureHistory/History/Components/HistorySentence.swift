import DesignSystem
import HistoryDomain

/// Sentence of an entry (BR-HIS-01): `his_<type>` with the entry data; groups use the `_group` variants.
enum HistorySentence {
    static func text(for row: HistoryRow) -> String {
        let head = row.head
        if row.isGroup, let group = groupKey(head.type) {
            var args = head.data
            args["actor"] = actor(head)
            args["count"] = String(row.entries.count)
            if head.type == "place_created" { args["n"] = String(row.entries.count) }
            return tr(group, args)
        }
        return text(for: head)
    }

    static func text(for entry: HistoryEntry) -> String {
        var args = entry.data
        args["actor"] = actor(entry)
        let sentence = tr("his_\(entry.type)", args)
        // System events have no actor in the sentence: "Hệ thống · Chuyến đi đã bắt đầu".
        return entry.actorName == nil ? tr("common_dot_join", ["a": tr("his_actor_system"), "b": sentence]) : sentence
    }

    static func actor(_ entry: HistoryEntry) -> String {
        guard entry.actorMemberId != nil || entry.actorName != nil else { return tr("his_actor_system") }
        return entry.actorName ?? tr("his_deleted_user")
    }

    private static func groupKey(_ type: String) -> String? {
        switch type {
        case "place_created": "his_place_created_group"
        case "wishlist_scheduled": "his_wishlist_scheduled_group"
        default: nil
        }
    }
}
