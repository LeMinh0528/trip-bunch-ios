import CoreModel
import CoreModelUI
import DesignSystem
import Sync

/// Copy of SCR-025 §5 built from a `SyncItem`.
enum SyncText {
    static func entityName(_ entity: SyncEntity) -> String {
        switch entity {
        case .expense: tr("syn_entity_expense")
        case .place: tr("syn_entity_place")
        case .placeVote: tr("syn_entity_place_vote")
        case .tripFavorite: tr("syn_entity_trip_favorite")
        case .chatMessage: tr("syn_entity_chat_message")
        case .prepItem: tr("syn_entity_prep_item")
        }
    }

    static func icon(_ entity: SyncEntity) -> String {
        switch entity {
        case .expense: Icon.receipt
        case .place: Icon.pin
        case .placeVote: Icon.heart
        case .tripFavorite: Icon.star
        case .chatMessage: Icon.chat
        case .prepItem: "checklist"
        }
    }

    /// "Khoản chi · Chợ đêm" (entity name capitalised like the wireframe).
    static func title(_ item: SyncItem) -> String {
        let name = entityName(item.entity)
        return tr("common_dot_join", ["a": name.prefix(1).uppercased() + name.dropFirst(), "b": item.label])
    }

    /// Lower-case reason used inside sentences (`syn_reason_*`).
    static func reason(_ item: SyncItem) -> String {
        if item.isOrphan { return tr("syn_reason_not_member") }
        switch item.rejectReason {
        // A chat message is refused with TRIP_LOCKED when the chat is off or the trip archived (CHAT.md §8).
        case .tripLocked: return tr(item.entity == .chatMessage ? "syn_reason_chat_closed" : "syn_reason_trip_locked")
        case .forbidden: return tr("syn_reason_forbidden")
        case .notMember: return tr("syn_reason_not_member")
        case .archived: return tr("err_reject_reason_archived")
        case .validation, .none: return tr("syn_reason_validation")
        }
    }

    /// "Đồng bộ đang dừng: khoản chi "Chợ đêm" bị từ chối — trip đã chốt sổ. Chạm để xử lý."
    static func pausedBanner(_ item: SyncItem) -> String {
        tr("syn_trip_paused_rejected", [
            "item": tr("syn_item_quoted", ["entity": entityName(item.entity), "label": item.label]),
            "reason": reason(item),
        ])
    }
}
