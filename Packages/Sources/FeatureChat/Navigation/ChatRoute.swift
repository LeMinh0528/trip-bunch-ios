import ChatDomain
import CoreModel
import SwiftUI
import TripDomain

/// Public entry of FeatureChat (SCR-019). The room is presented by SCR-028 over its tabs (TRD-07), so the App builds it
/// with `chatView` inside the trip detail rather than through a route.
public struct ChatDependencies {
    let chat: any ChatRepository
    let observeTripMembers: ObserveTripMembersUseCase
    let connectivity: any Connectivity
    let sendMessage: SendChatMessageUseCase

    public init(
        chat: any ChatRepository, observeTripMembers: ObserveTripMembersUseCase, connectivity: any Connectivity,
        sendMessage: SendChatMessageUseCase
    ) {
        self.chat = chat
        self.observeTripMembers = observeTripMembers
        self.connectivity = connectivity
        self.sendMessage = sendMessage
    }
}

/// Every way out of the room; SCR-028 owns the presentation.
public struct ChatNavigation {
    let close: @MainActor () -> Void
    /// Header members block → SCR-028 Members tab (CHT-13).
    let openMembers: @MainActor () -> Void
    /// "Chưa gửi được · Xem" → SCR-025 (CHT-10).
    let openSyncStatus: @MainActor () -> Void
    /// The server says the chat is off / the trip archived (409 TRIP_LOCKED, CHT-14).
    let closedRemotely: @MainActor () -> Void

    public init(
        close: @escaping @MainActor () -> Void, openMembers: @escaping @MainActor () -> Void,
        openSyncStatus: @escaping @MainActor () -> Void, closedRemotely: @escaping @MainActor () -> Void
    ) {
        self.close = close
        self.openMembers = openMembers
        self.openSyncStatus = openSyncStatus
        self.closedRemotely = closedRemotely
    }
}

@MainActor
public func chatView(_ tripId: TripID, dependencies d: ChatDependencies, navigation: ChatNavigation) -> some View {
    ChatView(
        viewModel: ChatViewModel(
            tripId: tripId, chat: d.chat, observeTripMembers: d.observeTripMembers, connectivity: d.connectivity,
            sendMessage: d.sendMessage
        ),
        navigation: navigation
    )
}
